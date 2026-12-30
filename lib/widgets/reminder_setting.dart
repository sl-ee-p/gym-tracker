import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../models/reminder_schedule.dart';

/// One weekly reminder: an on/off switch, the weekdays it fires on, and the
/// time. Every change saves immediately and reschedules — see
/// UserProvider.updateWorkoutReminder.
class ReminderSetting extends StatelessWidget {
  const ReminderSetting({
    super.key,
    required this.icon,
    required this.title,
    required this.schedule,
    required this.defaultDays,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final ReminderSchedule schedule;

  /// The days a freshly switched-on reminder starts with, so the switch
  /// alone does something useful.
  final Set<int> defaultDays;
  final Future<void> Function(ReminderSchedule) onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = schedule.isEnabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon),
          title: Text(title),
          subtitle: Text(
            enabled
                ? AppLocalizations.of(context).settingsReminderAt(
                    _describeDays(context, schedule.days),
                    formatMinutesOfDay(schedule.minutesOfDay),
                  )
                : AppLocalizations.of(context).commonOff,
          ),
          value: enabled,
          onChanged: (on) => onChanged(
            ReminderSchedule(
              days: on ? defaultDays : const {},
              minutesOfDay: schedule.minutesOfDay,
            ),
          ),
        ),
        if (enabled) ...[
          Wrap(
            spacing: 4,
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                FilterChip(
                  label: Text(
                    L10nFormat.weekdayNarrow(day),
                    semanticsLabel: L10nFormat.weekday(day),
                  ),
                  showCheckmark: false,
                  selected: schedule.days.contains(day),
                  onSelected: (selected) {
                    final days = Set<int>.from(schedule.days);
                    selected ? days.add(day) : days.remove(day);
                    onChanged(
                      ReminderSchedule(
                        days: days,
                        minutesOfDay: schedule.minutesOfDay,
                      ),
                    );
                  },
                ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: Text(AppLocalizations.of(context).settingsTime),
            trailing: Text(
              formatMinutesOfDay(schedule.minutesOfDay),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: schedule.hour,
                  minute: schedule.minute,
                ),
              );
              if (picked == null) return;
              await onChanged(
                ReminderSchedule(
                  days: schedule.days,
                  minutesOfDay: picked.hour * 60 + picked.minute,
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  static String _describeDays(BuildContext context, Set<int> days) {
    if (days.length == 7) return AppLocalizations.of(context).settingsEveryDay;
    return (days.toList()..sort()).map(L10nFormat.weekdayShort).join(', ');
  }
}
