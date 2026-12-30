import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fails for every button on screen that a screen reader can't press.
///
/// A `Semantics(button: true, excludeSemantics: true)` around an `InkWell`
/// takes the ink's tap away with the rest: TalkBack reads the button, and a
/// double tap does nothing. Give it the same `onTap`. For a
/// page at rest: one that slides or scrolls takes no taps from anyone.
void expectButtonsArePressable(WidgetTester tester, {String? reason}) {
  final dead = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    final flags = data.flagsCollection;
    if (flags.isButton &&
        !flags.isHidden &&
        flags.isEnabled != Tristate.isFalse &&
        !data.hasAction(SemanticsAction.tap)) {
      dead.add('"${data.label}"${data.tooltip.isEmpty ? '' : ' (${data.tooltip})'}');
    }
    // What is merged into this one isn't there on its own.
    if (node.mergeAllDescendantsIntoThisNode) return;
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(tester.binding.rootPipelineOwner.semanticsOwner?.rootSemanticsNode ??
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  expect(dead, isEmpty, reason: 'buttons without a tap${reason == null ? '' : ', $reason'}');
}
