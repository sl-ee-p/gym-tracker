import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../models/achievement.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../providers/workout_provider.dart';
import '../services/workout_repository.dart';
import '../utils/app_spacing.dart';
import '../utils/round_totals.dart';
import '../utils/weight_format.dart';
import '../widgets/loading_indicator.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../widgets/workout_heatmap_card.dart';
import 'progress_screen.dart';

/// Every personal record and round total, month by month, newest first. They
/// only ever add up, see [Achievement].
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});

  /// Records read at a time.
  static const page = 50;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final _repository = WorkoutRepository();
  List<Achievement> _records = const [];
  List<Achievement> _totals = const [];
  bool _loaded = false;
  bool _hasMore = false;
  bool _reading = false;
  bool _failed = false;

  /// What was read from: a workout corrected meanwhile starts it over.
  (int, String)? _from;
  int _load = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final from = (
      context.watch<WorkoutProvider>().historyVersion,
      context.watch<UserProvider>().weightUnit,
    );
    if (from == _from) return;
    _from = from;
    unawaited(_start());
  }

  Future<List<Achievement>> _page(int offset) async => [
    for (final row in await _repository.getRecentPersonalRecords(
      limit: RecordsScreen.page,
      offset: offset,
    ))
      ProgressProvider.recordOf(row),
  ];

  Future<void> _start() async {
    final load = ++_load;
    final unit = _from!.$2;
    _reading = true;
    try {
      final (records, work) = await (
        _page(0),
        _repository.getWorkoutWork(),
      ).wait;
      if (!mounted || load != _load) return;
      setState(() {
        _records = records;
        _totals = roundTotals(work, inUnit: (kg) => kgToUnit(kg, unit));
        _hasMore = records.length == RecordsScreen.page;
        _loaded = true;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Could not load the records: $e');
      if (mounted && load == _load) setState(() => _failed = true);
    } finally {
      if (load == _load) _reading = false;
    }
  }

  Future<void> _more() async {
    if (_reading || !_hasMore) return;
    final load = _load;
    _reading = true;
    try {
      final next = await _page(_records.length);
      if (!mounted || load != _load) return;
      setState(() {
        _records = [..._records, ...next];
        _hasMore = next.length == RecordsScreen.page;
      });
    } catch (e) {
      debugPrint('Could not load more records: $e');
      if (mounted && load == _load) setState(() => _failed = true);
    } finally {
      if (load == _load) _reading = false;
    }
  }

  /// Newest first. A total older than the last record read waits for the
  /// records between them.
  List<Achievement> get _shown {
    final upTo = _hasMore ? _records.last.date : null;
    final all = [
      ..._records,
      for (final total in _totals)
        if (upTo == null || !total.date.isBefore(upTo)) total,
    ];
    mergeSort(all, compare: (a, b) => b.date.compareTo(a.date));
    return all;
  }

  void _open(int exerciseId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ProgressScreen(initialExerciseId: exerciseId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(title: Text(l10n.recordsTitle)),
      body: _failed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.recordsLoadError),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(
                    onPressed: () {
                      setState(() => _failed = false);
                      unawaited(_start());
                    },
                    child: Text(l10n.commonRetry),
                  ),
                ],
              ),
            )
          : !_loaded
          ? const LoadingIndicator()
          : _list(l10n),
    );
  }

  Widget _list(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final unit = _from!.$2;
    final note = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final shown = _shown;
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(l10n.recordsEmpty),
      );
    }
    bool startsMonth(int i) =>
        i == 0 ||
        shown[i].date.year != shown[i - 1].date.year ||
        shown[i].date.month != shown[i - 1].date.month;
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      itemCount: shown.length + 1,
      itemBuilder: (context, i) {
        if (i == shown.length) {
          if (_hasMore) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _more());
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: LoadingIndicator(),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: Text(l10n.recordsNote, style: note),
          );
        }
        final each = shown[i];
        final id = each.exerciseId;
        // It and the month each on their own for a screen reader, or the record
        // is read before its month.
        final row = Semantics(
          container: true,
          child: AchievementRow(
            achievement: each,
            weightUnit: unit,
            onTap: id == null ? null : () => _open(id),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (startsMonth(i))
              Padding(
                padding: EdgeInsets.only(
                  top: i == 0 ? 0 : AppSpacing.lg,
                  bottom: AppSpacing.xs,
                ),
                child: Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    L10nFormat.monthYear(each.date),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
            if (id == null)
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(child: row),
              )
            else
              row,
          ],
        );
      },
    );
  }
}
