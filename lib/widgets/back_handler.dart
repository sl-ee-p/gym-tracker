import 'package:material_ui/material_ui.dart';

/// Takes the system's Back for something inside a page: a tab, an overlay.
///
/// Android's Back closes the route, and every [PopScope] on a route hears of
/// it. Two nested ones (Progress inside the app's shell) would both act on
/// one press, so the shell went to Home and Progress to its first tab at
/// once. With these, the innermost [enabled] one acts and the others don't.
class BackHandler extends StatefulWidget {
  const BackHandler({
    super.key,
    required this.enabled,
    required this.onBack,
    required this.child,
  });

  /// There is something to go back from here.
  final bool enabled;
  final VoidCallback onBack;
  final Widget child;

  @override
  State<BackHandler> createState() => _BackHandlerState();
}

class _BackHandlerState extends State<BackHandler> {
  _BackHandlerState? _outer;
  final _inner = <_BackHandlerState>{};

  bool get _takesBack => widget.enabled || _inner.any((s) => s._takesBack);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final outer = context
        .dependOnInheritedWidgetOfExactType<_BackHandlerScope>()
        ?.state;
    if (identical(outer, _outer)) return;
    _outer?._inner.remove(this);
    _outer = outer?.._inner.add(this);
  }

  @override
  void dispose() {
    _outer?._inner.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.enabled,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop || !widget.enabled) return;
      if (_inner.any((s) => s._takesBack)) return;
      widget.onBack();
    },
    child: _BackHandlerScope(state: this, child: widget.child),
  );
}

class _BackHandlerScope extends InheritedWidget {
  const _BackHandlerScope({required this.state, required super.child});

  final _BackHandlerState state;

  @override
  bool updateShouldNotify(_BackHandlerScope old) => old.state != state;
}
