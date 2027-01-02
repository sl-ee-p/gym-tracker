import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/feature_settings.dart';
import '../providers/rest_timer_controller.dart';
import '../providers/user_provider.dart';
import '../screens/customize_rest_screen.dart';
import '../theme/app_theme.dart';
import '../theme/numeric_text_styles.dart';
import '../utils/app_spacing.dart';
import '../utils/rest_duration_format.dart';
import '../l10n/app_localizations.dart';

/// A rest timer that opens on a duration picker (rather than always
/// launching a fixed countdown), with its own gradient-ring countdown and a
/// chime + burst animation on completion.
///
/// This is a *view* over [RestTimerController]: the countdown itself lives
/// there, so it keeps running when this is dismissed or the whole workout
/// screen is unmounted. Closing this widget no longer stops anything — only
/// the Stop control does.
class RestTimerWidget extends StatefulWidget {
  /// Closes the overlay. The timer is deliberately left running.
  final VoidCallback? onDismiss;

  /// The exercise being rested from. Its own rest, if it has one, is what the
  /// picker opens on.
  final Exercise? exercise;

  /// Saves the time picked as [exercise]'s own rest.
  final ValueChanged<Duration>? onKeep;

  const RestTimerWidget({super.key, this.onDismiss, this.exercise, this.onKeep});

  @override
  State<RestTimerWidget> createState() => _RestTimerWidgetState();
}

class _RestTimerWidgetState extends State<RestTimerWidget>
    with TickerProviderStateMixin {
  static const _ringSize = 220.0;
  static const _ringStroke = 12.0;

  /// The only countdown-ish state left here, and it is genuinely local: the
  /// picker's value *before* a timer exists.
  Duration _selectedDuration = RestTimerController.defaultDuration;
  bool _seededSelection = false;

  Duration? get _ownRest => switch (widget.exercise?.restSeconds) {
    null => null,
    final seconds => Duration(seconds: seconds),
  };

  /// What the picker opens on: the exercise's own rest, or the last one used.
  Duration _opensOn(RestTimerController controller) =>
      RestTimerController.clampDuration(
        _ownRest ?? controller.lastUsedDuration,
      );

  /// Drives the ring. It reads the controller's wall clock rather than owning
  /// any countdown, and only runs while this widget is mounted and the timer
  /// is running.
  Timer? _ringTimer;
  Duration? _ringStep;

  /// The ring's 0..1 fill, updated at [_ringStep]. In a ValueNotifier so
  /// only the CustomPaint listening to it repaints.
  final ValueNotifier<double> _ringProgress = ValueNotifier<double>(0);

  /// The burst plays once per completion. It can no longer be fired by the
  /// completion itself — this widget is usually unmounted when a rest ends —
  /// so it is triggered on *observing* the completed phase, including when
  /// the user reopens the modal afterwards.
  bool _burstPlayed = false;

  late final AnimationController _pulseController;
  late final AnimationController _completeController;

  RestTimerController? _controller;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _completeController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = context.read<RestTimerController>();
    if (identical(controller, _controller)) return;

    _controller?.removeListener(_onControllerChanged);
    _controller = controller..addListener(_onControllerChanged);
    _lastPhase = controller.phase;
    unawaited(controller.refreshAlertProblem());

    if (!_seededSelection) {
      _seededSelection = true;
      _selectedDuration =
          _opensOn(controller);
    }
    _syncToController();
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerChanged);
    _stopRingTimer();
    _ringProgress.dispose();
    _pulseController.dispose();
    _completeController.dispose();
    super.dispose();
  }

  RestTimerPhase? _lastPhase;

  void _onControllerChanged() {
    if (!mounted) return;
    final controller = _controller;
    // When returning to idle (e.g. tapping "Change time" after starting a
    // rest), re-sync the setup picker with lastUsedDuration instead of
    // keeping a stale initial selection. Only then: it also notifies while
    // idle (the alert check on opening), over what was picked meanwhile.
    if (controller != null &&
        controller.phase == RestTimerPhase.idle &&
        _lastPhase != RestTimerPhase.idle) {
      _selectedDuration =
          _opensOn(controller);
    }
    _lastPhase = controller?.phase;
    _syncToController();
    setState(() {});
  }

  /// Brings every local animation into line with the controller's phase.
  void _syncToController() {
    final controller = _controller;
    if (controller == null) return;

    if (controller.isRunning) {
      _startRingTimer(controller);
    } else {
      _stopRingTimer();
    }
    // Now, not at the ring's next step: after ±30 s the digits would jump
    // first and the ring up to a tenth of a second later.
    _ringProgress.value = controller.progress;

    if (controller.isCompleted) {
      if (!_burstPlayed) {
        _burstPlayed = true;
        _completeController.forward(from: 0);
      }
    } else {
      _burstPlayed = false;
    }

    _updateUrgency();
  }

  /// Repaints the ring each time its end has moved by about half a pixel,
  /// the least that can be seen: on every frame for a short rest, a dozen
  /// times a second for five minutes. More often only warms the phone up.
  void _startRingTimer(RestTimerController controller) {
    final steps = math.pi * (_ringSize - _ringStroke) *
        MediaQuery.devicePixelRatioOf(context) * 2;
    final step = Duration(
      microseconds: (controller.totalDuration.inMicroseconds / steps)
          .clamp(8000, 100000)
          .round(),
    );
    if (_ringTimer != null && step == _ringStep) return;
    _ringTimer?.cancel();
    _ringStep = step;
    _ringTimer = Timer.periodic(step, (_) {
      _ringProgress.value = controller.progressAt(DateTime.now());
    });
  }

  void _stopRingTimer() {
    _ringTimer?.cancel();
    _ringTimer = null;
  }

  void _updateUrgency() {
    final controller = _controller;
    final urgent = controller != null &&
        controller.isRunning &&
        controller.remaining <= const Duration(seconds: 3);
    if (urgent && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!urgent && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  void _adjustSetupDuration(int seconds) {
    setState(() {
      _selectedDuration = RestTimerController.clampDuration(
        _selectedDuration + Duration(seconds: seconds),
      );
    });
  }

  /// Closes the overlay without touching the countdown.
  void _dismiss() => widget.onDismiss?.call();

  // --- Build ---------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // Already subscribed via _controller.addListener(_onControllerChanged) in
    // didChangeDependencies; read() avoids a redundant second subscription.
    final controller = _controller ?? context.read<RestTimerController>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            switch (controller.phase) {
              RestTimerPhase.idle => _buildSetup(context, controller),
              RestTimerPhase.running ||
              RestTimerPhase.paused =>
                _buildRunning(context, controller),
              RestTimerPhase.completed => _buildCompleted(context, controller),
            },
            if (controller.alertProblem case final problem?)
              _alertProblemRow(context, controller, problem),
          ],
        ),
      ),
    );
  }

  /// Says that the alert for this rest won't come, or not on time, and opens
  /// the setting that decides it.
  Widget _alertProblemRow(
    BuildContext context,
    RestTimerController controller,
    RestAlertProblem problem,
  ) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Row(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 20,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              switch (problem) {
                RestAlertProblem.blocked => l10n.restAlertBlocked,
                RestAlertProblem.late => l10n.restAlertLate,
              },
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: controller.solveAlertProblem,
            child: Text(l10n.restAlertAllow),
          ),
        ],
      ),
    );
  }

  Widget _header(
    BuildContext context, {
    required String title,
    required IconData icon,
    Color? color,
    String? closeTooltip,
  }) {
    final onColor = color ?? Theme.of(context).colorScheme.primary;
    return Row(
      children: [
        Icon(icon, color: onColor),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const CustomizeRestScreen(),
            ),
          ),
          icon: const Icon(Icons.tune, size: 20),
          tooltip: AppLocalizations.of(context).customiseRestMenu,
        ),
        IconButton(
          onPressed: _dismiss,
          icon: const Icon(Icons.close, size: 20),
          tooltip: closeTooltip ?? AppLocalizations.of(context).commonClose,
        ),
      ],
    );
  }

  Widget _buildSetup(BuildContext context, RestTimerController controller) {
    final colorScheme = Theme.of(context).colorScheme;
    final step = context.setting(RestSettings.steps).less;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, title: AppLocalizations.of(context).restTimerTitle, icon: Icons.timer_outlined),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _StepperButton(
              seconds: -step,
              onTap: () => _adjustSetupDuration(-step),
            ),
            const SizedBox(width: AppSpacing.xl),
            // Flexible: the card has less than 140 to spare on a 360 dp phone.
            Flexible(
              child: SizedBox(
                width: 140,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatDuration(_selectedDuration),
                    textAlign: TextAlign.center,
                    style: NumericTextStyles.display(color: colorScheme.onSurface),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xl),
            _StepperButton(
              seconds: step,
              onTap: () => _adjustSetupDuration(step),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: context.setting(RestSettings.presets).map((seconds) {
            final preset = Duration(seconds: seconds);
            final selected = preset == _selectedDuration;
            return ChoiceChip(
              label: Text(_formatDuration(preset)),
              selected: selected,
              onSelected: (_) => setState(() => _selectedDuration = preset),
            );
          }).toList(),
        ),
        if (widget.exercise case final exercise? when widget.onKeep != null) ...[
          const SizedBox(height: AppSpacing.md),
          if (_selectedDuration == _ownRest)
            // As tall as the button, or the card jumps when it is tapped.
            Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              child: Text(
                AppLocalizations.of(context).restOwnFor(exercise.name),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            TextButton(
              onPressed: () => widget.onKeep!(_selectedDuration),
              child: Text(
                AppLocalizations.of(context).restKeepFor(
                  _formatDuration(_selectedDuration),
                  exercise.name,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: AppSpacing.md),
        ] else
          const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          // One exercise's own rest isn't what the others should open on.
          onPressed: () => controller.start(
            _selectedDuration,
            remember: _selectedDuration != _ownRest,
          ),
          icon: const Icon(Icons.play_arrow),
          label: Text(AppLocalizations.of(context).restStart),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          ),
        ),
      ],
    );
  }

  Widget _buildRunning(BuildContext context, RestTimerController controller) {
    final colorScheme = Theme.of(context).colorScheme;
    final isRunning = controller.isRunning;
    final steps = context.setting(RestSettings.steps);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(
          context,
          title: AppLocalizations.of(context).restTimerTitle,
          icon: Icons.timer,
          closeTooltip: AppLocalizations.of(context).restCloseKeepsRunning,
        ),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          width: _ringSize,
          height: _ringSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Only this subtree rebuilds as the ring moves, and the
              // boundary keeps the workout behind the sheet out of the
              // repaint: a step costs one arc.
              RepaintBoundary(
                child: ValueListenableBuilder<double>(
                  valueListenable: _ringProgress,
                  builder: (context, progress, _) => CustomPaint(
                    size: const Size.square(_ringSize),
                    painter: _TimerRingPainter(
                      progress: progress,
                      trackColor: colorScheme.outline.withValues(alpha: 0.15),
                      startColor: colorScheme.primary,
                      endColor: colorScheme.secondary,
                      strokeWidth: _ringStroke,
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 1.0 + 0.06 * _pulseController.value;
                  // With a filterQuality the text is scaled as one picture.
                  // Without, each letter is rounded to a pixel by itself and
                  // the digits wobble.
                  return Transform.scale(
                    scale: scale,
                    filterQuality: scale > 1 ? FilterQuality.medium : null,
                    child: child,
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatDuration(controller.remaining, roundUp: true),
                      style: NumericTextStyles.display(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isRunning ? AppLocalizations.of(context).restRemaining : AppLocalizations.of(context).restPaused,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton.outlined(
              onPressed: controller.stop,
              icon: const Icon(Icons.restart_alt),
              tooltip: AppLocalizations.of(context).restChangeTime,
            ),
            IconButton.filled(
              onPressed: isRunning ? controller.pause : controller.resume,
              icon: Icon(isRunning ? Icons.pause : Icons.play_arrow),
              tooltip: isRunning ? AppLocalizations.of(context).restPause : AppLocalizations.of(context).restResume,
              style: IconButton.styleFrom(
                minimumSize: const Size(64, 64),
              ),
            ),
            // Was "Skip Rest", which shared the ✕'s meaning. Now the two are
            // distinct: ✕ closes the sheet, this ends the rest.
            IconButton.outlined(
              onPressed: () {
                controller.stop();
                _dismiss();
              },
              icon: const Icon(Icons.stop_rounded),
              tooltip: AppLocalizations.of(context).restStop,
              style: IconButton.styleFrom(
                foregroundColor: colorScheme.error,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final seconds in [
              -steps.more,
              -steps.less,
              steps.less,
              steps.more,
            ])
              _buildTimeAdjustButton(
                _signed(seconds),
                () => controller.adjust(Duration(seconds: seconds)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildCompleted(BuildContext context, RestTimerController controller) {
    final success = context.semanticColors;
    // Captured before "Done" resets the controller, so the caption doesn't
    // blank out during the dismissal frame.
    final total = controller.totalDuration;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(context,
            title: AppLocalizations.of(context).restComplete,
            icon: Icons.check_circle,
            color: success.success),
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          width: 180,
          height: 180,
          child: AnimatedBuilder(
            animation: _completeController,
            builder: (context, child) {
              final t = _completeController.value;
              return Stack(
                alignment: Alignment.center,
                children: [
                  _burstRing(t, delay: 0.0, color: success.success),
                  _burstRing(t, delay: 0.2, color: success.success),
                  Transform.scale(
                    scale: Curves.elasticOut.transform(t.clamp(0.0, 1.0)),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: success.successContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check_rounded,
                          size: 52, color: success.onSuccessContainer),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          AppLocalizations.of(context).restFinishedBody(_formatDuration(total)),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  controller.acknowledgeCompletion();
                  _dismiss();
                },
                child: Text(AppLocalizations.of(context).commonDone),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                // Back to idle, which is the setup view.
                onPressed: controller.stop,
                icon: const Icon(Icons.replay),
                label: Text(AppLocalizations.of(context).restStartNew),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _burstRing(double t, {required double delay, required Color color}) {
    final local = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
    final scale = 0.4 + local * 1.0;
    final opacity = (1 - local) * 0.5;
    return Opacity(
      opacity: opacity,
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 3),
          ),
        ),
      ),
    );
  }

  Widget _buildTimeAdjustButton(String label, VoidCallback onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        minimumSize: const Size(50, 35),
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  String _formatDuration(Duration duration, {bool roundUp = false}) =>
      formatRestDuration(duration, roundUp: roundUp);
}

/// "-15s", "+30s".
String _signed(int seconds) => '${seconds > 0 ? '+' : ''}${seconds}s';

class _StepperButton extends StatelessWidget {
  /// What a tap adds, or takes away under 0.
  final int seconds;
  final VoidCallback onTap;

  const _StepperButton({required this.seconds, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      onPressed: onTap,
      icon: Icon(seconds > 0 ? Icons.add : Icons.remove),
      tooltip: _signed(seconds),
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    );
  }
}

/// Draws the countdown ring: a faint full track plus a gradient progress
/// arc (rounded caps) that sweeps clockwise from the top as time elapses.
class _TimerRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;

  _TimerRingPainter({
    required this.progress,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweepAngle <= 0) return;

    // The round start cap sticks out before the top, where the gradient has
    // wrapped round to endColor. So the seam sits behind the cap, or halfway
    // through the gap once the ring has nearly closed.
    final capAngle = strokeWidth / 2 / radius;
    final seam = math.min(capAngle, (2 * math.pi - sweepAngle) / 2);
    final progressPaint = Paint()
      ..shader = SweepGradient(
        startAngle: seam,
        endAngle: seam + math.max(sweepAngle, 0.001),
        colors: [startColor, endColor],
        transform: GradientRotation(-math.pi / 2 - seam),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _TimerRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.trackColor != trackColor;
}
