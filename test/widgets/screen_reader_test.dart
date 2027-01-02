// What TalkBack says and in which order, as heard on a phone on 1 Jan 2027
// (docs/device-checks.md, plan 13): these are the places where it was wrong.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/dialogs/target_weight_dialog.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/body/panel_parts.dart';
import 'package:gym_app/screens/settings/appearance_section.dart';
import 'package:gym_app/screens/settings/workout_section.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/stage_pills.dart';
import 'package:gym_app/widgets/set_input_form.dart';
import 'package:gym_app/widgets/superset_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  Widget host(Widget child, {String language = 'en', bool reader = false}) =>
      MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(accessibleNavigation: reader),
          child: child!,
        ),
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => UserProvider()),
            ChangeNotifierProvider(create: (_) => ExerciseProvider()),
            ChangeNotifierProvider(create: (_) => CoachProvider()),
          ],
          child: Scaffold(body: child),
        ),
      );

  /// What a finger moving on from item to item comes across.
  List<String> walk(WidgetTester tester) => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.getSemanticsData() case final data)
        data.label.isEmpty ? data.tooltip : data.label,
  ];

  SetInputForm form() => SetInputForm(
    exercise: Exercise(id: 1, name: 'Bench Press', categoryId: 1),
    onSetAdded: (_, _, _, _, _, _, _, _) {},
    undoLastSet: () => () {},
    onRestTimerRequested: () {},
  );

  testWidgets('a superset is read in order, each exercise on its own', (
    tester,
  ) async {
    Widget card(String name) => Column(
      children: [
        Text(name),
        IconButton(
          onPressed: () {},
          tooltip: '$name options',
          icon: const Icon(Icons.more_vert),
        ),
      ],
    );
    await tester.pumpWidget(
      host(
        ListView(
          children: [
            SupersetCard(children: [card('Curl'), card('Fly')]),
          ],
        ),
      ),
    );
    expect(walk(tester), [
      'Superset',
      'Curl',
      'Curl options',
      'Fly',
      'Fly options',
    ]);
    // The words of one aren't the whole block's.
    final fly = tester.getSemantics(find.text('Fly'));
    expect(
      fly.rect.height,
      lessThan(tester.getSize(find.byType(SupersetCard)).height / 2),
    );
  });

  testWidgets('the set form has no stops that say "Space", and a message '
      'under a field still moves nothing', (tester) async {
    await tester.pumpWidget(host(SingleChildScrollView(child: form())));
    for (final label in walk(tester)) {
      expect(label.trim(), isNotEmpty);
    }
    final field = find.byType(TextFormField).first;
    final before = tester.getSize(field);
    await tester.tap(find.widgetWithText(FilledButton, 'Add Set'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .any((field) => field.decoration?.errorText != null),
      isTrue,
    );
    expect(tester.getSize(field), before);
  });

  for (final reader in [false, true]) {
    testWidgets(
      'the message after a set ${reader ? 'waits for' : 'goes '
                'without'} a screen reader',
      (tester) async {
        await tester.pumpWidget(
          host(SingleChildScrollView(child: form()), reader: reader),
        );
        await tester.enterText(find.byType(TextFormField).at(0), '100');
        await tester.enterText(find.byType(TextFormField).at(1), '5');
        await tester.tap(find.widgetWithText(FilledButton, 'Add Set'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 10));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Undo'), reader ? findsOneWidget : findsNothing);
        await tester.pump(const Duration(seconds: 15));
        await tester.pumpAndSettle();
        expect(find.text('Undo'), findsNothing);
      },
    );
  }

  testWidgets('a number is read with its name', (tester) async {
    await tester.pumpWidget(
      host(
        const PanelFigures([
          PanelFigure(value: '21 cm', label: 'Chest'),
          PanelFigure(value: '17 cm', label: 'Waist'),
        ]),
      ),
    );
    expect(walk(tester), ['21 cm\nChest', '17 cm\nWaist']);
  });

  testWidgets('words cut short are read in full', (tester) async {
    await tester.pumpWidget(
      host(
        StagePills<int>(
          choices: const {1: 'Oggi', 7: '7 g'},
          spoken: const {7: '7 giorni'},
          selected: 1,
          onSelected: (_) {},
        ),
      ),
    );
    expect(walk(tester), ['Oggi', '7 giorni']);
  });

  testWidgets('in Settings each name comes right before its choices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 9000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        const SingleChildScrollView(
          child: Column(children: [AppearanceSection(), WorkoutSection()]),
        ),
      ),
    );
    final read = walk(tester);
    expect(
      read,
      containsAllInOrder(['Theme', 'Light', 'Dark', 'Language', 'English']),
    );
    expect(read.indexOf('Light'), read.indexOf('Theme') + 1);
    final unit = read.indexOf('Weight Unit');
    expect(read[unit + 1], startsWith('Kilograms'));
    expect(read[unit + 3], startsWith('Default bar weight'));
    // Not "50%".
    expect([
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.getSemanticsData().value,
    ], contains(matches(RegExp(r'^\d / week$'))));
  });

  testWidgets('the help in the weight goal dialog isn’t cut off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(
        language: 'it',
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showTargetWeightDialog(context),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final help = lookupAppLocalizations(const Locale('it')).targetHelp;
    expect(
      tester.renderObject<RenderParagraph>(find.text(help)).didExceedMaxLines,
      isFalse,
    );
  });
}
