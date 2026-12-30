import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/body_provider.dart';
import '../../utils/app_date.dart';
import 'body_labels.dart';

/// "‹ Yesterday ›": the day whose habits are shown and changed. A tap on the
/// day picks any other.
class DayNav extends StatelessWidget {
  const DayNav({super.key, required this.day, required this.onDay});

  final DateTime day;

  /// Called once the day's habits are there.
  final ValueChanged<DateTime> onDay;

  Future<void> _go(BuildContext context, DateTime to) async {
    await context.read<BodyProvider>().reachBack(to);
    if (context.mounted) onDay(to);
  }

  Future<void> _pick(BuildContext context) async {
    final today = startOfDay(BodyProvider.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
    );
    if (picked != null && context.mounted) await _go(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isToday = isSameDay(day, BodyProvider.now());
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => _go(context, addDays(day, -1)),
          icon: const Icon(Icons.chevron_left),
          tooltip: l10n.habitDayBefore,
        ),
        TextButton.icon(
          onPressed: () => _pick(context),
          icon: const Icon(Icons.calendar_today_outlined, size: 16),
          label: Text(dayLabel(l10n, day)),
        ),
        IconButton(
          onPressed: isToday ? null : () => _go(context, addDays(day, 1)),
          icon: const Icon(Icons.chevron_right),
          tooltip: l10n.habitDayAfter,
        ),
      ],
    );
  }
}
