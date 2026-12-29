import 'package:material_ui/material_ui.dart';
import '../../models/analytics.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_date.dart';
import '../../utils/app_spacing.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/l10n_format.dart';
import '../../l10n/load_format.dart';
import 'analytics_common.dart';

/// Every personal record, newest first, grouped under its exercise.
class PersonalRecordsCard extends StatefulWidget {
  const PersonalRecordsCard({
    super.key,
    required this.records,
    required this.weightUnit,
  });

  final List<PersonalRecordEntry> records;
  final String weightUnit;

  @override
  State<PersonalRecordsCard> createState() => _PersonalRecordsCardState();
}

class _PersonalRecordsCardState extends State<PersonalRecordsCard> {
  /// Collapsed by default: with a long history this list is the tallest thing
  /// on the tab, and it's a reference rather than something to scroll past.
  bool _expanded = false;

  static const _collapsedCount = 5;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final records = widget.records;

    if (records.isEmpty) {
      return AnalyticsCard(
        title: AppLocalizations.of(context).analyticsRecords,
        child: EmptySection(
          message: AppLocalizations.of(context).analyticsRecordsEmpty,
        ),
      );
    }

    final visible =
        _expanded ? records : records.take(_collapsedCount).toList();
    final hidden = records.length - visible.length;

    return AnalyticsCard(
      title: AppLocalizations.of(context).analyticsRecords,
      subtitle: AppLocalizations.of(context).analyticsRecordsCount(records.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final record in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                children: [
                  Icon(Icons.trending_up,
                      size: 14, color: context.semanticColors.success),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      record.exerciseName,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    record.reps == null
                        ? formatLoad(record.weightKg,
                            unit: widget.weightUnit, type: record.loadType)
                        : '${formatLoad(record.weightKg, unit: widget.weightUnit, type: record.loadType)}'
                            ' × ${record.reps}',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SizedBox(
                    width: 62,
                    child: Text(
                      _shortDate(record.date),
                      textAlign: TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (hidden > 0 || _expanded)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? AppLocalizations.of(context).analyticsShowLess : AppLocalizations.of(context).progressShowMore(hidden)),
              ),
            ),
        ],
      ),
    );
  }

  String _shortDate(DateTime date) {
    final days = daysBetween(date, DateTime.now());
    if (days == 0) return AppLocalizations.of(context).relativeToday;
    if (days == 1) return AppLocalizations.of(context).relativeYesterday;
    if (days > 1 && days < 7) {
      return AppLocalizations.of(context).relativeDaysAgo(days);
    }
    return L10nFormat.date(date);
  }
}
