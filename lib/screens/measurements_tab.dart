import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/body_measurement.dart';
import '../providers/body_provider.dart';
import '../providers/user_provider.dart';
import '../services/measurement_repository.dart';
import '../utils/app_spacing.dart';
import '../utils/length_format.dart';
import '../utils/weight_format.dart';
import '../widgets/app_overflow_menu.dart';
import '../widgets/chart_axis.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../l10n/enum_labels.dart';
import '../widgets/app_sheet.dart';
import '../widgets/loading_indicator.dart';

/// Body measurements: the latest value of each type, with the change since
/// the entry before it, plus a per-type history. Lives next to body weight
/// on the Weight tab.
///
/// Talks to [MeasurementRepository] directly, as the weight half of the tab
/// does with WeightRepository, and tells [BodyProvider], which keeps what the
/// Body screen and its Home card show.
class MeasurementsTab extends StatefulWidget {
  const MeasurementsTab({super.key});

  @override
  State<MeasurementsTab> createState() => _MeasurementsTabState();
}

class _MeasurementsTabState extends State<MeasurementsTab> {
  final MeasurementRepository _repository = MeasurementRepository();
  Map<MeasurementType, List<BodyMeasurement>> _latest = const {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final latest = await _repository.getLatestPerType();
      if (!mounted) return;
      setState(() {
        _latest = latest;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading measurements: $e');
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).measureLoadError('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final lengthUnit = lengthUnitFor(user.weightUnit);
    final isMinor = user.body.isMinorIn(DateTime.now().year);
    final types = [
      for (final type in MeasurementType.values)
        if (!isMinor || type != MeasurementType.bodyFat) type,
    ];
    final theme = Theme.of(context);

    if (_isLoading) return const LoadingIndicator();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        FilledButton.icon(
          onPressed: () => _logMeasurements(lengthUnit, types),
          icon: const Icon(Icons.add),
          label: Text(AppLocalizations.of(context).measureLog),
        ),
        const SizedBox(height: AppSpacing.lg),
        Card(
          child: Column(
            children: [
              for (final type in types)
                _MeasurementRow(
                  type: type,
                  entries: _latest[type] ?? const [],
                  lengthUnit: lengthUnit,
                  onTap: () => _openHistory(type),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          AppLocalizations.of(context).measureUnitsHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// One dialog for a whole session: every type as an optional field, so a
  /// monthly check-in is one screen, and logging just a waist still works.
  Future<void> _logMeasurements(
    String lengthUnit,
    List<MeasurementType> types,
  ) async {
    final entries = await showDialog<List<BodyMeasurement>>(
      context: context,
      builder: (_) => _LogMeasurementsDialog(
        lengthUnit: lengthUnit,
        types: types,
      ),
    );
    if (entries == null || entries.isEmpty || !mounted) return;

    try {
      for (final entry in entries) {
        await _repository.insertMeasurement(entry);
      }
      _tellBody();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).measureSaved(entries.length)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).measureSaveError('$e'))),
      );
    }
  }

  Future<void> _openHistory(MeasurementType type) async {
    await showAppSheet<void>(
      context: context,
      builder: (_) => _MeasurementHistorySheet(
        type: type,
        repository: _repository,
      ),
    );
    // Entries may have been edited or deleted from the sheet.
    _tellBody();
    await _load();
  }

  void _tellBody() {
    if (mounted) unawaited(context.read<BodyProvider?>()?.reload());
  }
}

/// Formats a stored value for [type]: a length in [lengthUnit], or a
/// percentage for body fat.
String _formatValue(MeasurementType type, double value, String lengthUnit) =>
    type.isLength
        ? formatLength(value, lengthUnit: lengthUnit)
        : '${formatDecimal(value)}%';

String _formatDate(DateTime date) => L10nFormat.date(date);

class _MeasurementRow extends StatelessWidget {
  const _MeasurementRow({
    required this.type,
    required this.entries,
    required this.lengthUnit,
    required this.onTap,
  });

  final MeasurementType type;

  /// Newest first, at most two.
  final List<BodyMeasurement> entries;
  final String lengthUnit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final latest = entries.isEmpty ? null : entries.first;
    final previous = entries.length > 1 ? entries[1] : null;

    String? change;
    if (latest != null && previous != null) {
      final delta = latest.value - previous.value;
      final shown = type.isLength ? cmToUnit(delta.abs(), lengthUnit) : delta.abs();
      final suffix = type.isLength ? ' $lengthUnit' : '%';
      // Treat tiny sub-display differences that round to 0 as no change,
      // preventing "+0 cm" / "−0 in".
      change = shown < 0.005
          ? AppLocalizations.of(context).measureNoChange
          : '${delta > 0 ? '+' : '−'}${formatDecimal(shown)}$suffix';
    }

    return ListTile(
      title: Text(type.localizedLabel(AppLocalizations.of(context))),
      subtitle: Text(
        latest == null ? AppLocalizations.of(context).measureNoEntries : _formatDate(latest.date),
        style: muted,
      ),
      trailing: latest == null
          ? const Icon(Icons.chevron_right)
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatValue(type, latest.value, lengthUnit),
                  style: theme.textTheme.titleSmall,
                ),
                if (change != null) Text(change, style: muted),
              ],
            ),
      onTap: onTap,
    );
  }
}

class _LogMeasurementsDialog extends StatefulWidget {
  const _LogMeasurementsDialog({
    required this.lengthUnit,
    required this.types,
  });

  final String lengthUnit;
  final List<MeasurementType> types;

  @override
  State<_LogMeasurementsDialog> createState() => _LogMeasurementsDialogState();
}

class _LogMeasurementsDialogState extends State<_LogMeasurementsDialog> {
  late final Map<MeasurementType, TextEditingController> _controllers = {
    for (final type in widget.types) type: TextEditingController(),
  };
  DateTime _date = DateTime.now();

  /// The fields Save found something wrong in.
  Set<MeasurementType> _invalid = const {};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalizations.of(context).measureLog),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: Text(_formatDate(_date)),
              subtitle: Text(AppLocalizations.of(context).measureFillIn),
              onTap: _pickDate,
            ),
            for (final type in widget.types)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TextField(
                  controller: _controllers[type],
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [DecimalWeightInputFormatter()],
                  decoration: InputDecoration(
                    labelText: type.localizedLabel(AppLocalizations.of(context)),
                    suffixText: type.isLength ? widget.lengthUnit : '%',
                    border: const OutlineInputBorder(),
                    isDense: true,
                    errorText: _invalid.contains(type)
                        ? AppLocalizations.of(context).measureInvalid
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppLocalizations.of(context).commonCancel),
        ),
        FilledButton(onPressed: _save, child: Text(AppLocalizations.of(context).commonSave)),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null || !mounted) return;
    // Keep the time of day, so two check-ins on one day still sort.
    final now = DateTime.now();
    setState(() => _date = DateTime(
        picked.year, picked.month, picked.day, now.hour, now.minute));
  }

  void _save() {
    final entries = <BodyMeasurement>[];
    final invalid = <MeasurementType>{};
    for (final type in widget.types) {
      final text = _controllers[type]!.text;
      if (text.trim().isEmpty) continue;
      final value = type.isLength
          ? parseLengthToCm(text, lengthUnit: widget.lengthUnit)
          : double.tryParse(text.trim().replaceAll(',', '.'));
      if (value == null ||
          !value.isFinite ||
          value <= 0 ||
          (type == MeasurementType.bodyFat && value > 100)) {
        invalid.add(type);
        continue;
      }
      entries.add(BodyMeasurement(type: type, value: value, date: _date));
    }
    // Closing would drop them without a word.
    if (invalid.isNotEmpty) {
      setState(() => _invalid = invalid);
      return;
    }
    Navigator.of(context).pop(entries);
  }
}

class _MeasurementHistorySheet extends StatefulWidget {
  const _MeasurementHistorySheet({
    required this.type,
    required this.repository,
  });

  final MeasurementType type;
  final MeasurementRepository repository;

  @override
  State<_MeasurementHistorySheet> createState() =>
      _MeasurementHistorySheetState();
}

class _MeasurementHistorySheetState extends State<_MeasurementHistorySheet> {
  List<BodyMeasurement> _entries = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await widget.repository.getEntries(widget.type);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading ${widget.type.key} history: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lengthUnit = lengthUnitFor(context.watch<UserProvider>().weightUnit);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        if (_isLoading) {
          return const LoadingIndicator();
        }
        return ListView(
          controller: scrollController,
          // Clear the navigation bar too: edge-to-edge draws under it.
          padding: EdgeInsets.fromLTRB(
              AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg + MediaQuery.paddingOf(context).bottom),
          children: [
            Text(widget.type.localizedLabel(AppLocalizations.of(context)), style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            if (_entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Text(
                  AppLocalizations.of(context).measureNoEntriesBody,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (_entries.length >= 2) ...[
              SizedBox(height: 200, child: _buildChart(context, lengthUnit)),
              const SizedBox(height: AppSpacing.lg),
            ],
            // Newest first to read, while the chart runs oldest to newest.
            for (final entry in _entries.reversed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_formatValue(widget.type, entry.value, lengthUnit)),
                subtitle: Text(
                  entry.notes == null || entry.notes!.isEmpty
                      ? _formatDate(entry.date)
                      : '${_formatDate(entry.date)} · ${entry.notes}',
                ),
                trailing: AppOverflowMenu(
                  tooltip: AppLocalizations.of(context).measureEntryOptions,
                  items: [
                    AppMenuItem(
                      label: AppLocalizations.of(context).commonEdit,
                      icon: Icons.edit,
                      onSelected: () => _edit(entry, lengthUnit),
                    ),
                    AppMenuItem(
                      label: AppLocalizations.of(context).commonDelete,
                      icon: Icons.delete,
                      isDestructive: true,
                      onSelected: () => _delete(entry),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildChart(BuildContext context, String lengthUnit) {
    final colorScheme = Theme.of(context).colorScheme;
    double display(double value) =>
        widget.type.isLength ? cmToUnit(value, lengthUnit) : value;
    final spots = [
      for (var i = 0; i < _entries.length; i++)
        FlSpot(i.toDouble(), display(_entries[i].value)),
    ];
    final axis = computeNiceAxis(spots.map((s) => s.y).toList());

    return LineChart(
      LineChartData(
        minY: axis.minY,
        maxY: axis.maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: axis.interval,
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colorScheme.inverseSurface,
            getTooltipItems: (spots) => [
              for (final spot in spots)
                () {
                  final entry =
                      _entries[spot.x.round().clamp(0, _entries.length - 1)];
                  final formatted = widget.type.isLength
                      ? formatLength(entry.value, lengthUnit: lengthUnit)
                      : '${formatDecimal(entry.value)}%';
                  return LineTooltipItem(
                    '${L10nFormat.date(entry.date)}\n$formatted',
                    TextStyle(
                      color: colorScheme.onInverseSurface,
                      fontSize: 12,
                    ),
                  );
                }(),
            ],
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: axis.interval,
              getTitlesWidget: (value, meta) => Text(
                formatChartAxisValue(value, interval: axis.interval),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            // Straight segments: a spline would invent values between
            // measurements that were never taken.
            isCurved: false,
            color: colorScheme.secondary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BodyMeasurement entry, String lengthUnit) async {
    final isLength = widget.type.isLength;
    final edited = await showDialog<({String text, String notes})>(
      context: context,
      builder: (context) => _EditMeasurementDialog(
        type: widget.type,
        lengthUnit: lengthUnit,
        initialValueText: formatDecimal(
          isLength ? cmToUnit(entry.value, lengthUnit) : entry.value,
        ),
        initialNotes: entry.notes ?? '',
      ),
    );
    if (edited == null || !mounted) return;

    final text = edited.text;
    final notes = edited.notes.trim();
    final value = isLength
        ? parseLengthToCm(text, lengthUnit: lengthUnit)
        : double.tryParse(text.trim().replaceAll(',', '.'));
    final invalidBodyFat = !isLength && value != null && value > 100;
    if (value == null || !value.isFinite || value <= 0 || invalidBodyFat) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).measureInvalid)),
      );
      return;
    }

    try {
      await widget.repository.updateMeasurement(BodyMeasurement(
        id: entry.id,
        type: entry.type,
        value: value,
        date: entry.date,
        notes: notes.isEmpty ? null : notes,
      ));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).measureUpdateError('$e'))),
      );
    }
  }

  Future<void> _delete(BodyMeasurement entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).measureDeleteTitle),
        content: Text(AppLocalizations.of(context).measureDeleteBody(widget.type.localizedLabel(AppLocalizations.of(context)).toLowerCase(), _formatDate(entry.date))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.repository.deleteMeasurement(entry.id!);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).measureDeleteError('$e'))),
      );
    }
  }
}

class _EditMeasurementDialog extends StatefulWidget {
  const _EditMeasurementDialog({
    required this.type,
    required this.lengthUnit,
    required this.initialValueText,
    required this.initialNotes,
  });

  final MeasurementType type;
  final String lengthUnit;
  final String initialValueText;
  final String initialNotes;

  @override
  State<_EditMeasurementDialog> createState() => _EditMeasurementDialogState();
}

class _EditMeasurementDialogState extends State<_EditMeasurementDialog> {
  late final TextEditingController _valueController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController(text: widget.initialValueText);
    _notesController = TextEditingController(text: widget.initialNotes);
  }

  @override
  void dispose() {
    _valueController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isLength = widget.type.isLength;
    return AlertDialog(
      scrollable: true,
      title: Text(
        l10n.measureEditTitle(widget.type.localizedLabel(l10n).toLowerCase()),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _valueController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [DecimalWeightInputFormatter()],
            decoration: InputDecoration(
              labelText: widget.type.localizedLabel(l10n),
              suffixText: isLength ? widget.lengthUnit : '%',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: l10n.setNotesOptional,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            text: _valueController.text,
            notes: _notesController.text,
          )),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
