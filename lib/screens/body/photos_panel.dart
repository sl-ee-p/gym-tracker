import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../body/body_shape.dart';
import '../../body/photo_measure.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../providers/body_provider.dart';
import '../../providers/user_provider.dart';
import '../../services/body_photo_store.dart';
import '../../utils/app_spacing.dart';
import '../../utils/length_format.dart';
import '../../widgets/app_sheet.dart';
import '../../widgets/body/body_state.dart';
import 'body_labels.dart';
import 'panel_parts.dart';
import 'photo_editor_screen.dart';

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
      if (file != null && mounted) {
        await _import(file.path, await BodyPhotoStore.askedView());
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
    if (file != null && mounted) await _import(file.path, view);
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
      for (final MapEntry(key: girth, value: cm) in result.girths.entries) {
        await body.logMeasurement(
          BodyState.typesOf(girth).single,
          cm,
          notes: l10n.bodyPhotoUseNote,
        );
      }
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
        if (_pairs(photos) case final pairs when pairs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _CompareCard(pairs: pairs),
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
      ],
    );
  }

  /// The first and the last photo of each view that has two.
  static Map<PhotoView, (BodyPhoto, BodyPhoto)> _pairs(List<BodyPhoto> photos) {
    final pairs = <PhotoView, (BodyPhoto, BodyPhoto)>{};
    for (final view in PhotoView.values) {
      final of = [
        for (final photo in photos)
          if (photo.view == view) photo,
      ];
      if (of.length > 1) pairs[view] = (of.first, of.last);
    }
    return pairs;
  }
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
  const _CompareCard({required this.pairs});

  final Map<PhotoView, (BodyPhoto, BodyPhoto)> pairs;

  @override
  State<_CompareCard> createState() => _CompareCardState();
}

class _CompareCardState extends State<_CompareCard> {
  PhotoView? _view;
  double _split = .5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final view = widget.pairs.containsKey(_view)
        ? _view!
        : widget.pairs.keys.first;
    final (before, after) = widget.pairs[view]!;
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
        if (widget.pairs.length > 1)
          ChoiceChips<PhotoView>(
            choices: {
              for (final view in widget.pairs.keys) view: view.label(l10n),
            },
            isSelected: (v) => v == view,
            onTap: (v) => setState(() => _view = v),
          ),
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
        PanelNote(l10n.bodyPhotoCompareHint),
      ],
    );
  }

  /// [photo] placed so that its head and feet are at 6% and 95% of the
  /// frame, and the line between them in its middle.
  static Widget _aligned(BodyPhoto photo, Size frame) {
    final points = photo.points;
    final height = frame.height * .89 / (points.feet.y - points.head.y);
    final width = height * photo.aspect;
    final middle = (points.head.x + points.feet.x) / 2;
    return Positioned(
      left: frame.width / 2 - middle * width,
      top: frame.height * .06 - points.head.y * height,
      width: width,
      height: height,
      child: Image.file(photo.file, fit: BoxFit.fill, gaplessPlayback: true),
    );
  }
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
