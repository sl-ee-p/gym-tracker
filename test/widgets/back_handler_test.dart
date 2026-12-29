// One press of Back does one thing: the innermost handler with somewhere to
// go back from takes it. Two PopScopes on one route both acted, so Back on
// Progress's second tab left Progress altogether.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/widgets/back_handler.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the innermost enabled one acts, and only that', (tester) async {
    var shellTab = 3, innerTab = 2;
    var overlay = true;
    late StateSetter setState;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => StatefulBuilder(
                  builder: (_, set) {
                    setState = set;
                    return BackHandler(
                      enabled: shellTab != 0,
                      onBack: () => set(() => shellTab = 0),
                      child: BackHandler(
                        enabled: innerTab != 0,
                        onBack: () => set(() => innerTab = 0),
                        child: BackHandler(
                          enabled: overlay,
                          onBack: () => set(() => overlay = false),
                          child: Text('$shellTab $innerTab $overlay'),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    Future<void> back(String after) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(after), findsOneWidget);
    }

    await back('3 2 false');
    await back('3 0 false');
    await back('0 0 false');
    // One in the middle with nothing to do passes it on.
    setState(() {
      shellTab = 2;
      overlay = true;
    });
    await tester.pump();
    await back('2 0 false');
    await back('0 0 false');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(find.text('0 0 false'), findsNothing);
  });

  testWidgets('one that has left the page has no say', (tester) async {
    var withInner = true, shellTab = 1;
    late StateSetter setState;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, set) {
            setState = set;
            return BackHandler(
              enabled: shellTab != 0,
              onBack: () => set(() => shellTab = 0),
              child: withInner
                  ? BackHandler(
                      enabled: true,
                      onBack: () {},
                      child: Text('$shellTab'),
                    )
                  : Text('$shellTab'),
            );
          },
        ),
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    setState(() => withInner = false);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('0'), findsOneWidget);
  });
}
