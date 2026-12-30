import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../providers/rest_timer_controller.dart';

/// Asks for Android's "Alarms & reminders" once per install, as the first
/// rest starts without it. Android 14 leaves it off for a new install, and
/// the end of a rest can then come minutes late. The lifter decides whether
/// to go to the system's page; afterwards only the timer's sheet and System
/// health bring it up.
class ExactAlarmPrompt extends StatefulWidget {
  const ExactAlarmPrompt({super.key, required this.child});

  final Widget child;

  static const askedKey = 'rest_exact_alarms_asked';

  @override
  State<ExactAlarmPrompt> createState() => _ExactAlarmPromptState();
}

class _ExactAlarmPromptState extends State<ExactAlarmPrompt> {
  late final RestTimerController _timer = context.read<RestTimerController>();
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _timer.addListener(_onTimer);
  }

  @override
  void dispose() {
    _timer.removeListener(_onTimer);
    super.dispose();
  }

  void _onTimer() {
    // Notifications come first: while they are off, there is no alert at all.
    if (_checked ||
        !_timer.isRunning ||
        _timer.alertProblem != RestAlertProblem.late) {
      return;
    }
    _checked = true;
    unawaited(_ask());
  }

  Future<void> _ask() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(ExactAlarmPrompt.askedKey) ?? false) return;
    await prefs.setBool(ExactAlarmPrompt.askedKey, true);
    if (!mounted) return;
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.exactAlarmAskTitle),
          content: Text(l10n.exactAlarmAskBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.coachNotNow),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.exactAlarmAskOpen),
            ),
          ],
        );
      },
    );
    if (allow == true) _timer.solveAlertProblem();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
