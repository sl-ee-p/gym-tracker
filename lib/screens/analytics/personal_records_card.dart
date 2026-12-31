import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/achievement.dart';
import '../../models/analytics.dart';
import '../../widgets/workout_heatmap_card.dart';
import 'analytics_common.dart';

/// The latest personal records, each opening its exercise, and the way to all
/// of them.
class PersonalRecordsCard extends StatelessWidget {
  const PersonalRecordsCard({
    super.key,
    required this.records,
    required this.weightUnit,
    required this.onOpenExercise,
  });

  final List<PersonalRecordEntry> records;
  final String weightUnit;
  final ValueChanged<int> onOpenExercise;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnalyticsCard(
      title: l10n.analyticsRecords,
      subtitle: l10n.analyticsAllTime,
      child: records.isEmpty
          ? EmptySection(message: l10n.analyticsRecordsEmpty)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final record in records)
                  AchievementRow(
                    achievement: Achievement(
                      kind: AchievementKind.personalRecord,
                      title: record.exerciseName,
                      date: record.date,
                      weightKg: record.weightKg,
                      loadType: record.loadType,
                      reps: record.reps,
                    ),
                    weightUnit: weightUnit,
                    maxLines: 2,
                    onTap: switch (record.exerciseId) {
                      null => null,
                      final id => () => onOpenExercise(id),
                    },
                  ),
                const AllRecordsButton(),
              ],
            ),
    );
  }
}
