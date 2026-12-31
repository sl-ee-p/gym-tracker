import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/rest_timer_controller.dart';

/// A tap starts a rest of [duration], without changing the one the timer's
/// own picker remembers.
class RestChip extends StatelessWidget {
  const RestChip({
    super.key,
    required this.duration,
    required this.label,
    this.semanticsLabel,
  });

  final Duration duration;
  final String label;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    // Null without a timer above (widget tests): the chip is then inert.
    final busy = context.select<RestTimerController?, bool?>(
      (t) => t == null ? null : t.isRunning || t.isPaused,
    );
    // Disabled while resting, but the suggested time still matters: the
    // default 38% label was about 2.3:1, so a filled chip with a muted label
    // (plan 1, V2.4).
    final enabled = busy == false;
    final scheme = Theme.of(context).colorScheme;
    final muted = enabled ? null : scheme.onSurfaceVariant;
    return ActionChip(
      avatar: Icon(Icons.timer_outlined, size: 18, color: muted),
      label: Text(
        label,
        semanticsLabel: semanticsLabel,
        style: muted == null ? null : TextStyle(color: muted),
      ),
      disabledColor: scheme.surfaceContainerHighest,
      onPressed: enabled
          ? () {
              FocusManager.instance.primaryFocus?.unfocus();
              context.read<RestTimerController>().start(
                duration,
                remember: false,
              );
            }
          : null,
    );
  }
}
