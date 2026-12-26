import 'package:material_ui/material_ui.dart';

/// A centred spinner that shows itself only when a load takes long enough to
/// notice. Most take a few milliseconds here, and a spinner for one or two
/// frames reads as a flicker.
class LoadingIndicator extends StatefulWidget {
  const LoadingIndicator({super.key});

  @override
  State<LoadingIndicator> createState() => _LoadingIndicatorState();
}

class _LoadingIndicatorState extends State<LoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final _wait = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    // Mostly a delay: a phone with animations turned off, which cuts them to
    // a twentieth, needs it just as much.
    animationBehavior: AnimationBehavior.preserve,
  )..forward();

  late final _opacity = CurvedAnimation(
    parent: _wait,
    curve: const Interval(0.6, 1),
  );

  @override
  void dispose() {
    _opacity.dispose();
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: FadeTransition(
      opacity: _opacity,
      child: const CircularProgressIndicator(),
    ),
  );
}
