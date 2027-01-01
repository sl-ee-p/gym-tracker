import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../body/body_shape.dart';
import '../../body/photo_align.dart';
import '../../body/photo_measure.dart';
import '../../dialogs/passphrase_dialogs.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/backup_errors.dart';
import '../../l10n/l10n_format.dart';
import '../../models/body_measurement.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/body_photo_store.dart';
import '../../services/file_share.dart';
import '../../services/photo_archive.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../utils/length_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'panel_parts.dart';
import 'photo_editor_screen.dart';
import 'weight_note.dart';

extension PhotoViewL10n on PhotoView {
  String label(AppLocalizations l) => switch (this) {
    PhotoView.front => l.bodyPhotoFront,
    PhotoView.side => l.bodyPhotoSide,
    PhotoView.back => l.bodyPhotoBack,
  };
}

/// Asks before a photo is deleted: there is no undo and no backup.
Future<bool> confirmPhotoDelete(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.commonDelete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Deletes the copy the file picker leaves in the cache: as large as the
/// archive.
Future<void> forgetPicked() async {
  try {
    await FilePicker.clearTemporaryFiles();
  } catch (e) {
    debugPrint('The picked copy is still there: $e');
  }
}

/// Flutter keeps the pictures it has shown in memory; a deleted photo has to
/// go from there too. In every size, so not one by one.
void forgetShownPhotos() => PaintingBinding.instance.imageCache.clear();

/// Under the figure on Photos: girths from two photos, and a before and
/// after of any of them.
class PhotosPanel extends StatefulWidget {
  const PhotosPanel({super.key, required this.state, required this.onShaped});

  final BodyState state;

  /// The girths were taken over: time to look at the figure.
  final VoidCallback onShaped;

  @override
  State<PhotosPanel> createState() => _PhotosPanelState();
}

class _PhotosPanelState extends State<PhotosPanel> {
  final _store = BodyPhotoStore();
  List<BodyPhoto>? _photos;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_recoverLost());
  }

  Future<void> _load() async {
    try {
      final photos = await _store.load();
      if (mounted) setState(() => _photos = photos);
    } catch (e) {
      debugPrint('Could not load the body photos: $e');
      if (mounted) setState(() => _photos = const []);
    }
  }

  /// Takes in the photo Android kept when it killed the app behind the
  /// camera, as the view it was taken for.
  Future<void> _recoverLost() async {
    if (!Platform.isAndroid) return;
    try {
      final lost = await ImagePicker().retrieveLostData();
      final file = lost.files?.firstOrNull;
      if (file != null) {
        final view = await BodyPhotoStore.askedView();
        if (mounted) {
          await _import(file.path, view);
        } else {
          try {
            await _store.add(file.path, view);
          } catch (e) {
            debugPrint('Could not import the lost photo: $e');
          } finally {
            await _deletePicked(file.path);
          }
        }
      }
    } on PlatformException catch (e) {
      debugPrint('No lost photo: $e');
    }
  }

  Future<void> _add(PhotoView view) async {
    final l10n = AppLocalizations.of(context);
    final source = await showAppSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.bodyPhotoCamera),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.bodyPhotoGallery),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    await BodyPhotoStore.rememberAsked(view);
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source);
    } on PlatformException catch (e) {
      debugPrint('No photo: $e');
      if (mounted) _say(l10n.commonErrorDetail(e.message ?? e.code));
      return;
    }
    if (file != null) {
      if (mounted) {
        await _import(file.path, view);
      } else {
        await _deletePicked(file.path);
      }
    }
  }

  Future<void> _import(String path, PhotoView view) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _importing = true);
    BodyPhoto? photo;
    try {
      photo = await _store.add(path, view);
    } catch (e) {
      debugPrint('Could not import the photo: $e');
    } finally {
      await _deletePicked(path);
    }
    if (!mounted) return;
    setState(() => _importing = false);
    if (photo == null) {
      _say(l10n.bodyPhotoFailed);
      return;
    }
    await _load();
    if (mounted) await _open(photo);
  }

  /// Deletes the picker's own copy, or the camera's, in the cache. The
  /// lifter's original is somewhere else and stays.
  static Future<void> _deletePicked(String path) async {
    try {
      final cache = await getTemporaryDirectory();
      if (p.isWithin(cache.path, path)) await File(path).delete();
    } catch (e) {
      debugPrint('Picked copy not deleted: $e');
    }
  }

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  String get _lengthUnit =>
      lengthUnitFor(context.read<UserProvider>().weightUnit);

  double? get _height => BodyShape.acceptsHeight(widget.state.settings.heightCm)
      ? widget.state.settings.heightCm
      : null;

  Future<void> _open(BodyPhoto photo) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoEditorScreen(
          photo: photo,
          store: _store,
          heightCm: _height,
          lengthUnit: _lengthUnit,
          // To put the points where they were the time before.
          previous: (_photos ?? const <BodyPhoto>[])
              .where(
                (other) =>
                    other.view == photo.view && other.date.isBefore(photo.date),
              )
              .lastOrNull,
        ),
      ),
    );
    await _load();
  }

  bool _using = false;

  Future<void> _use(PhotoGirths result) async {
    if (_using) return;
    _using = true;
    final l10n = AppLocalizations.of(context);
    final body = context.read<BodyProvider>();
    try {
      await body.logMeasurements({
        for (final MapEntry(key: girth, value: cm) in result.girths.entries)
          BodyState.typesOf(girth).single: cm,
      }, notes: l10n.bodyPhotoUseNote);
    } catch (e) {
      debugPrint('Could not save the girths: $e');
      if (mounted) _say(l10n.measureSaveError('$e'));
      return;
    } finally {
      _using = false;
    }
    if (mounted) widget.onShaped();
  }

  Future<void> _deleteAll(int count) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await confirmPhotoDelete(
      context,
      title: l10n.bodyPhotoDeleteAll,
      body: l10n.bodyPhotoDeleteAllBody(count),
    );
    if (!confirmed) return;
    try {
      await _store.deleteAll();
      forgetShownPhotos();
    } catch (e) {
      debugPrint('Could not delete the body photos: $e');
      if (mounted) _say(l10n.commonErrorDetail('$e'));
    }
    await _load();
  }

  bool _moving = false;

  /// Asks for a passphrase, writes every photo into one encrypted file, and
  /// offers to share it.
  Future<void> _makeArchive() async {
    if (_moving) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _moving = true);
    try {
      final now = DateTime.now().toIso8601String().split('.').first;
      final fileName = 'platelog_photos_${now.replaceAll(':', '-')}.platelog';
      String? location;
      final done = await showNewPassphraseDialog(
        context,
        title: l10n.photoArchiveMake,
        explanation: l10n.photoArchiveMakeBody,
        errorText: (e) => _archiveError(l10n, e),
        working: l10n.passphraseWorkingLong,
        onChosen: (passphrase) async =>
            location = await PhotoArchive().make(fileName, passphrase),
      );
      if (!done || location == null || !mounted) return;
      final share = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(l10n.settingsExportDone),
          content: SelectableText(l10n.photoArchiveMade(location!)),
          actions: [
            if (FileShare.isAvailable)
              TextButton.icon(
                onPressed: () => Navigator.of(context).pop(true),
                icon: const Icon(Icons.share_outlined),
                label: Text(l10n.exportShare),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.commonOk),
            ),
          ],
        ),
      );
      if (share != true) return;
      final shared = await FileShare.share(
        location!.split('/').last,
        mimeType: 'application/octet-stream',
      );
      if (!shared && mounted) _say(l10n.exportShareFailed);
    } finally {
      if (mounted) setState(() => _moving = false);
    }
  }

  /// Adds the photos of an archive that aren't here yet.
  Future<void> _bringInArchive() async {
    if (_moving) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _moving = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: l10n.photoArchiveBring,
        type: FileType.any,
      );
      if (file == null) return;
      final result = await PhotoArchive().bringIn(
        file.readAsByteStream(),
        ask: (opens) async =>
            mounted &&
            await showPassphraseDialog(
              context,
              opens,
              working: l10n.passphraseWorkingLong,
            ),
      );
      if (result == null) return;
      await _load();
      if (mounted) _say(l10n.photoArchiveIn(result.added, result.known));
    } catch (e) {
      debugPrint('Could not bring in the photos: $e');
      if (mounted) _say(_archiveError(l10n, e));
    } finally {
      await forgetPicked();
      if (mounted) setState(() => _moving = false);
    }
  }

  static String _archiveError(AppLocalizations l10n, Object error) =>
      switch (error) {
        PhotoArchiveException(:final problem) => switch (problem) {
          PhotoArchiveProblem.notArchive => l10n.photoArchiveNotOurs,
          PhotoArchiveProblem.backup => l10n.photoArchiveIsBackup,
          PhotoArchiveProblem.newer => l10n.backupErrorSealedNewer,
          PhotoArchiveProblem.damaged => l10n.photoArchiveDamaged,
          PhotoArchiveProblem.notWritten => l10n.photoArchiveNotWritten,
        },
        _ => l10n.passphraseFailed(dataErrorText(l10n, error)),
      };

  /// The newest photo of a view.
  BodyPhoto? _latest(PhotoView view) {
    for (final photo in (_photos ?? const <BodyPhoto>[]).reversed) {
      if (photo.view == view) return photo;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    if (widget.state.isMinor) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.md),
        child: PanelNote(l10n.bodyPhotosMinor),
      );
    }
    final photos = _photos ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Text(l10n.bodyPhotosTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.xs),
        PanelNote(l10n.bodyPhotosIntro),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            for (final view in PhotoView.values) ...[
              if (view.index > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _AddCard(
                  view: view,
                  onTap: _importing ? null : () => _add(view),
                ),
              ),
            ],
          ],
        ),
        if (_importing) ...[
          const SizedBox(height: AppSpacing.md),
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.xs),
          PanelNote(l10n.bodyPhotoSaving),
        ],
        const SizedBox(height: AppSpacing.md),
        PanelNote(l10n.bodyPhotosTips),
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: PanelNote(l10n.bodyPhotosPrivate)),
          ],
        ),
        if (_latest(PhotoView.front) case final front?) ...[
          const SizedBox(height: AppSpacing.lg),
          _ResultCard(
            front: front,
            side: _latest(PhotoView.side),
            heightCm: _height,
            lengthUnit: _lengthUnit,
            onUse: _use,
          ),
        ],
        if (_byView(photos) case final photos when photos.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _CompareCard(photos: photos),
        ],
        if (photos.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          PanelCard(
            title: l10n.bodyPhotoMine,
            children: [
              GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: .62,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final photo in photos.reversed)
                    _Thumb(photo: photo, onTap: () => _open(photo)),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: () => _deleteAll(photos.length),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.bodyPhotoDeleteAll),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        PanelCard(
          title: l10n.photoArchiveTitle,
          children: [
            PanelNote(l10n.photoArchiveBody),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                if (photos.isNotEmpty)
                  TextButton.icon(
                    onPressed: _moving ? null : _makeArchive,
                    icon: const Icon(Icons.lock_outline),
                    label: Text(l10n.photoArchiveMake),
                  ),
                TextButton.icon(
                  onPressed: _moving ? null : _bringInArchive,
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l10n.photoArchiveBring),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// The photos of each view that has two or more, oldest first.
  static Map<PhotoView, List<BodyPhoto>> _byView(List<BodyPhoto> photos) => {
    for (final view in PhotoView.values)
      if ([
            for (final photo in photos)
              if (photo.view == view) photo,
          ]
          case final of when of.length > 1)
        view: of,
  };
}

class _AddCard extends StatelessWidget {
  const _AddCard({required this.view, required this.onTap});

  final PhotoView view;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.md,
              horizontal: AppSpacing.xs,
            ),
            child: Column(
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(view.label(l10n), style: theme.textTheme.titleSmall),
                Text(
                  view == PhotoView.back
                      ? l10n.bodyPhotoForCompare
                      : l10n.bodyPhotoForMeasures,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What the photos measure, and the button that takes it over.
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.front,
    required this.side,
    required this.heightCm,
    required this.lengthUnit,
    required this.onUse,
  });

  final BodyPhoto front;
  final BodyPhoto? side;
  final double? heightCm;
  final String lengthUnit;
  final ValueChanged<PhotoGirths> onUse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final height = heightCm;
    if (height == null) {
      return PanelCard(
        title: l10n.bodyPhotoResult,
        children: [PanelNote(l10n.bodyPhotoNeedsHeight)],
      );
    }
    final result = PhotoGirths.from(
      front: front.points.widths(heightCm: height, aspect: front.aspect),
      side: side?.points.widths(heightCm: height, aspect: side!.aspect),
    );
    final fine = result.isPlausible;
    return PanelCard(
      title: l10n.bodyPhotoResult,
      children: [
        PanelFigures([
          for (final MapEntry(key: girth, value: cm) in result.girths.entries)
            PanelFigure(
              value: formatLength(
                (cm * 2).roundToDouble() / 2,
                lengthUnit: lengthUnit,
              ),
              label: girth.label(l10n),
            ),
        ]),
        const SizedBox(height: AppSpacing.md),
        PanelNote(
          '${result.hasDepth ? l10n.bodyPhotoResultBoth : l10n.bodyPhotoResultFront} '
          '${l10n.bodyPhotoResultNote}',
        ),
        if (!fine) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.bodyPhotoImplausible,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: fine ? () => onUse(result) : null,
          child: Text(l10n.bodyPhotoUse),
        ),
      ],
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.photo, required this.onTap});

  final BodyPhoto photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final label = photo.view.label(l10n);
    final date = L10nFormat.monthDay(photo.date);
    return Semantics(
      button: true,
      label: '$label, $date',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Image.file(
                  photo.file,
                  fit: BoxFit.cover,
                  cacheWidth: 320,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(label, maxLines: 1, style: theme.textTheme.labelMedium),
            Text(
              date,
              maxLines: 1,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two photos over each other with a divider to drag, scaled so that head
/// and feet fall on the same lines: the distance of the camera cancels out.
class _CompareCard extends StatefulWidget {
  const _CompareCard({required this.photos});

  /// Two or more of each view, oldest first.
  final Map<PhotoView, List<BodyPhoto>> photos;

  @override
  State<_CompareCard> createState() => _CompareCardState();
}

class _CompareCardState extends State<_CompareCard> {
  PhotoView? _view;
  double _split = .5;

  /// The files picked; the first and the last photo until then.
  String? _before;
  String? _after;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final view = widget.photos.containsKey(_view)
        ? _view!
        : widget.photos.keys.first;
    final photos = widget.photos[view]!;
    BodyPhoto of(String? path, BodyPhoto or) =>
        photos.where((photo) => photo.file.path == path).firstOrNull ?? or;
    final before = of(_before, photos.first);
    final after = of(_after, photos.last);
    final since = _changeBetween(context, before.date, after.date);
    Widget tag(BodyPhoto photo, Alignment alignment) => Align(
      alignment: alignment,
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.sm),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Text(
          L10nFormat.monthDay(photo.date),
          style: theme.textTheme.labelMedium?.copyWith(color: Colors.white),
        ),
      ),
    );

    return PanelCard(
      title: l10n.bodyPhotoCompare,
      children: [
        if (widget.photos.length > 1)
          ChoiceChips<PhotoView>(
            choices: {
              for (final view in widget.photos.keys) view: view.label(l10n),
            },
            isSelected: (v) => v == view,
            onTap: (v) => setState(() => _view = v),
          ),
        // With two there is nothing to pick.
        if (photos.length > 2) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _DatePick(
                  label: l10n.bodyPhotoBefore,
                  photos: photos,
                  picked: before,
                  onPick: (photo) => setState(() => _before = photo.file.path),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _DatePick(
                  label: l10n.bodyPhotoAfter,
                  photos: photos,
                  picked: after,
                  onPick: (photo) => setState(() => _after = photo.file.path),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.xs),
        AspectRatio(
          aspectRatio: 3 / 4,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              void move(Offset at) =>
                  setState(() => _split = (at.dx / size.width).clamp(0, 1));
              // A tenth a time for a screen reader, which wants to say where
              // the divider would go as well.
              final right = math.min(1.0, _split + .1);
              final left = math.max(0.0, _split - .1);
              String percent(double split) => '${(split * 100).round()}%';
              return Semantics(
                slider: true,
                label: l10n.bodyPhotoCompare,
                value: percent(_split),
                increasedValue: percent(right),
                decreasedValue: percent(left),
                onIncrease: () => setState(() => _split = right),
                onDecrease: () => setState(() => _split = left),
                child: GestureDetector(
                  onTapDown: (details) => move(details.localPosition),
                  onHorizontalDragUpdate: (details) =>
                      move(details.localPosition),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: ColoredBox(
                      color: Colors.black,
                      child: Stack(
                        children: [
                          _aligned(before, size),
                          ClipRect(
                            clipper: _RightOf(_split),
                            child: Stack(children: [_aligned(after, size)]),
                          ),
                          Positioned(
                            left: _split * size.width - 1.5,
                            top: 0,
                            bottom: 0,
                            width: 3,
                            child: ColoredBox(color: scheme.secondary),
                          ),
                          tag(before, Alignment.bottomLeft),
                          tag(after, Alignment.bottomRight),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (since != null) ...[
          Text(
            since,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        PanelNote(l10n.bodyPhotoCompareHint),
      ],
    );
  }

  /// "12 weeks · −3.4 kg · waist −3.5 cm": the time between two photos, and
  /// what was measured within three days of both. Null for the same day.
  static String? _changeBetween(BuildContext context, DateTime a, DateTime b) {
    final l10n = AppLocalizations.of(context);
    final body = context.watch<BodyProvider>();
    final unit = context.select<UserProvider, String>((u) => u.weightUnit);
    final days = daysBetween(a, b);
    if (days == 0) return null;
    double? near(Iterable<(int, double)> values, DateTime at) {
      final day = epochDay(at);
      (int, double)? best;
      for (final value in values) {
        final away = (value.$1 - day).abs();
        if (away <= 3 && (best == null || away <= (best.$1 - day).abs())) {
          best = value;
        }
      }
      return best?.$2;
    }

    String? change(
      Iterable<(int, double)> values,
      String Function(double) say,
    ) {
      final from = near(values, a), to = near(values, b);
      return from == null || to == null ? null : say(to - from);
    }

    final length = lengthUnitFor(unit);
    return [
      days.abs() < 14
          ? l10n.bodyPhotoDays(days.abs())
          : l10n.bodyPhotoWeeks((days.abs() / 7).round()),
      ?change([
        for (final each in body.weightTrend) (each.day, each.kg),
      ], (kg) => formatChange(kg, unit)),
      ?change(
        [
          for (final entry in body.measurements)
            if (entry.type == MeasurementType.waist)
              (epochDay(entry.date), entry.value),
        ],
        (cm) => l10n.bodyPhotoWaist(
          '${formatSigned((cmToUnit(cm, length) * 10).roundToDouble() / 10)} '
          '$length',
        ),
      ),
    ].join(' · ');
  }

  /// [photo] placed so that its head and feet are at 6% and 95% of the
  /// frame, and the line between them in its middle.
  static Widget _aligned(BodyPhoto photo, Size frame) {
    final place = placePhoto(
      photo.points,
      aspect: photo.aspect,
      head: frame.height * .06,
      feet: frame.height * .95,
      middle: frame.width / 2,
    );
    return Positioned(
      left: place.left,
      top: place.top,
      width: place.width,
      height: place.height,
      child: Image.file(photo.file, fit: BoxFit.fill, gaplessPlayback: true),
    );
  }
}

/// One end of the comparison: its date, and a menu of the others.
class _DatePick extends StatelessWidget {
  const _DatePick({
    required this.label,
    required this.photos,
    required this.picked,
    required this.onPick,
  });

  final String label;
  final List<BodyPhoto> photos;
  final BodyPhoto picked;
  final ValueChanged<BodyPhoto> onPick;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: picked.file.path,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final photo in photos)
        DropdownMenuItem(
          value: photo.file.path,
          child: Text(
            L10nFormat.dayMonthYear(photo.date),
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: (path) =>
        onPick(photos.firstWhere((photo) => photo.file.path == path)),
  );
}

class _RightOf extends CustomClipper<Rect> {
  const _RightOf(this.split);

  final double split;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(split * size.width, 0, size.width, size.height);

  @override
  bool shouldReclip(_RightOf old) => old.split != split;
}
