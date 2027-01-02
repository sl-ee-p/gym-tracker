// The set editor in pounds: what isn't touched stays what was logged. Shown
// rounded and read back, a weight came out a hair under itself, and a changed
// note could make or lose a record.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/dialogs/edit_set_dialog.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/models/exercise_set.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _InPounds extends UserProvider {
  @override
  String get weightUnit => 'lbs';
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final exercise = Exercise(id: 1, name: 'Bench press', categoryId: 1);
  final set = ExerciseSet(
    id: 5,
    workoutSessionId: 1,
    exerciseId: 1,
    setNumber: 1,
    weight: 100,
    reps: 5,
    timestamp: DateTime(2026, 12, 30, 18),
  );

  Future<ExerciseSet?> edit(
    WidgetTester tester,
    Future<void> Function() change, {
    ExerciseSet? of,
    List<ExerciseSet>? among,
  }) async {
    ExerciseSet? edited;
    await tester.pumpWidget(
      ChangeNotifierProvider<UserProvider>.value(
        value: _InPounds(),
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => edited = await showEditSetDialog(
                context,
                exercise: exercise,
                set: of ?? set,
                among: among ?? [set],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await change();
    await tester.ensureVisible(find.text(en.commonSave));
    await tester.tap(find.text(en.commonSave));
    await tester.pumpAndSettle();
    return edited;
  }

  final weight = find.byType(TextFormField).first;

  testWidgets('a changed number of reps leaves the weight alone', (
    tester,
  ) async {
    final edited = await edit(
      tester,
      () => tester.enterText(find.byType(TextFormField).at(1), '6'),
    );
    expect((edited!.weight, edited.reps), (100.0, 6));
  });

  testWidgets('a typed weight is read in pounds', (tester) async {
    final edited = await edit(tester, () => tester.enterText(weight, '225'));
    expect(edited!.weight, closeTo(102.06, .01));
  });

  group('completing the set before (plan 15)', () {
    final second = set.copyWith(id: 6, setNumber: 2, weight: 80, reps: 3);
    final chip = find.widgetWithText(FilterChip, en.setContinuesBefore);

    testWidgets('can be said afterwards, and never of a warm-up', (
      tester,
    ) async {
      final edited = await edit(tester, () async {
        await tester.ensureVisible(chip);
        await tester.tap(find.widgetWithText(FilterChip, en.setWarmup));
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }, of: second, among: [set, second]);
      expect(edited!.continuesSet, isTrue);
      expect(edited.isWarmup, isFalse);

      final warmup = await edit(tester, () async {
        await tester.ensureVisible(chip);
        await tester.tap(find.widgetWithText(FilterChip, en.setWarmup));
        await tester.pumpAndSettle();
      }, of: edited, among: [set, edited]);
      expect(warmup!.isWarmup, isTrue);
      expect(warmup.continuesSet, isFalse);
    });

    testWidgets('kept when something else is changed', (tester) async {
      final part = second.copyWith(continuesSet: true);
      final edited = await edit(tester, () async {
        // It has the number of the set it completes.
        expect(find.text(en.editSetTitle(1)), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).at(1), '4');
      }, of: part, among: [set, part]);
      expect(edited!.reps, 4);
      expect(edited.continuesSet, isTrue);
    });

    testWidgets('not offered to the first set, or after warm-ups only', (
      tester,
    ) async {
      await edit(tester, () async => expect(chip, findsNothing));
      await edit(
        tester,
        () async => expect(chip, findsNothing),
        of: second,
        among: [set.copyWith(isWarmup: true), second],
      );
    });
  });
}
