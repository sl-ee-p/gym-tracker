// Roadmap P1-M5: a new exercise named like an archived one offers that one
// back (audit I5), and merging across load types warns (audit I4). Real
// SQLite, Italian on a 360 dp phone.

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/screens/exercise_form_screen.dart';
import 'package:gym_app/l10n/app_locale.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/models/exercise.dart';
import 'package:gym_app/providers/exercise_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/screens/exercises_screen.dart';
import 'package:gym_app/services/database_helper.dart';
import 'package:gym_app/services/exercise_repository.dart';
import 'package:gym_app/theme/app_theme.dart';
import 'package:gym_app/widgets/body/body_assets.dart';
import 'package:gym_app/widgets/exercise_picker_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final it = lookupAppLocalizations(const Locale('it'));
  final en = lookupAppLocalizations(const Locale('en'));

  group('merge warning (I4)', () {
    Exercise ex(String name, LoadType type) =>
        Exercise(name: name, categoryId: 1, loadType: type);

    test('none when the load types match', () {
      for (final type in LoadType.values) {
        expect(mergeLoadTypeWarning(en, ex('A', type), ex('B', type)), isNull);
      }
    });

    test('names both types and fields for every pair that differs', () {
      for (final from in LoadType.values) {
        for (final to in LoadType.values) {
          if (from == to) continue;
          for (final l10n in [en, it]) {
            final text = mergeLoadTypeWarning(
              l10n,
              ex('Dips', from),
              ex('Dips machine', to),
            )!;
            expect(
              text,
              contains(
                from.name == 'external'
                    ? l10n.loadTypeExternal
                    : from == LoadType.bodyweight
                    ? l10n.loadTypeBodyweight
                    : l10n.loadTypeAssisted,
              ),
            );
            expect(text, contains('Dips machine'));
          }
        }
      }
      expect(
        mergeLoadTypeWarning(
          en,
          ex('Pull-ups', LoadType.bodyweight),
          ex('Lat pulldown', LoadType.external),
        ),
        contains('a logged added weight will count as weight'),
      );
    });
  });

  group('an archived name (I5)', () {
    late Directory tempDir;
    late Database db;
    late int archivedId;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = Directory.systemTemp.createTempSync('gym_app_archived_name');
      db = await DatabaseHelper().openDatabaseAt(
        p.join(tempDir.path, 'gym_tracker.db'),
      );
      DatabaseHelper.setDatabaseForTesting(db);
      final category =
          (await db.query('exercise_categories')).first['id'] as int;
      archivedId = await ExerciseRepository().insertExercise(
        Exercise(name: 'Trazioni', categoryId: category),
      );
      final workoutId = await db.insert('workout_sessions', {
        'date': DateTime(2026, 12, 1, 18).toIso8601String(),
        'isCompleted': 1,
      });
      await db.insert('exercise_sets', {
        'workoutSessionId': workoutId,
        'exerciseId': archivedId,
        'setNumber': 1,
        'weight': 0,
        'reps': 8,
        'timestamp': DateTime(2026, 12, 1, 18, 1).toIso8601String(),
      });
      expect(await ExerciseRepository().deleteOrArchive(archivedId), isTrue);
    });

    tearDown(() async {
      BodyAssets.reset();
      DatabaseHelper.setDatabaseForTesting(null);
      await db.close();
      tempDir.deleteSync(recursive: true);
      AppLocale.reset();
    });

    Future<void> settle(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    Future<ExerciseProvider> pumpForm(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final exercises = ExerciseProvider();
      await tester.runAsync(exercises.initialize);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: exercises),
            ChangeNotifierProvider.value(value: UserProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('it'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ExerciseFormScreen(initialName: 'trazioni'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return exercises;
    }

    // It was looked for by the text searched, not the name it was saved as.
    testWidgets('one created from the picker is picked, whatever its name', (
      tester,
    ) async {
      final exercises = await pumpForm(tester);
      final context = tester.element(find.byType(ExerciseFormScreen));
      Exercise? picked;
      unawaited(
        showExercisePickerSheet(
          context,
          allowCreateNew: true,
        ).then((exercise) => picked = exercise),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'panca');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(it.pickerCreateNamed('panca')));
      await tester.pumpAndSettle();
      final name = find.widgetWithText(TextFormField, 'panca');
      await tester.enterText(name, 'Panca stretta');
      await tester.tap(find.text(it.exerciseFormCategory).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.categoryPush).last);
      await tester.pumpAndSettle();
      final save = find.descendant(
        of: find.byType(ExerciseFormScreen).last,
        matching: find.widgetWithText(FilledButton, it.exercisesAdd),
      );
      await tester.ensureVisible(save.last);
      await tester.pumpAndSettle();
      await tester.tap(save.last);
      await settle(tester, () => picked != null);
      expect(picked?.name, 'Panca stretta');
      expect(picked?.id, exercises.findByName('panca stretta')!.id);
    });

    testWidgets('one brought back from the picker is picked too', (
      tester,
    ) async {
      await pumpForm(tester);
      final context = tester.element(find.byType(ExerciseFormScreen));
      Exercise? picked;
      unawaited(
        showExercisePickerSheet(
          context,
          allowCreateNew: true,
        ).then((exercise) => picked = exercise),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'lat');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(it.pickerCreateNamed('lat')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'lat'),
        'Trazioni',
      );
      await tester.pumpAndSettle();
      final save = find.descendant(
        of: find.byType(ExerciseFormScreen).last,
        matching: find.widgetWithText(FilledButton, it.exercisesAdd),
      );
      await tester.ensureVisible(save.last);
      await tester.pumpAndSettle();
      await tester.tap(save.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(it.exercisesUnarchive).last);
      await settle(tester, () => picked != null);
      expect(tester.takeException(), isNull);
      expect(picked?.id, archivedId);
    });

    testWidgets('saving offers Unarchive, which brings it back', (
      tester,
    ) async {
      final exercises = await pumpForm(tester);
      expect(exercises.getExerciseById(archivedId)!.isArchived, isTrue);

      final save = find.widgetWithText(FilledButton, it.exercisesAdd);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text(it.exerciseArchivedTitle('Trazioni')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.widgetWithText(FilledButton, it.exercisesUnarchive),
      );
      await settle(
        tester,
        () => !exercises.getExerciseById(archivedId)!.isArchived,
      );
      expect(exercises.getExerciseById(archivedId)!.isArchived, isFalse);
      expect(
        (await tester.runAsync(
          () =>
              db.query('exercises', where: 'name = ?', whereArgs: ['trazioni']),
        ))!,
        isEmpty,
        reason: 'no second exercise is created',
      );
    });

    testWidgets('Cancel keeps it archived and says why in the field', (
      tester,
    ) async {
      final exercises = await pumpForm(tester);
      final save = find.widgetWithText(FilledButton, it.exercisesAdd);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(it.commonCancel),
        ),
      );
      await tester.pumpAndSettle();

      expect(exercises.getExerciseById(archivedId)!.isArchived, isTrue);
      expect(
        find.text(it.exerciseFormNameArchived('Trazioni')),
        findsOneWidget,
      );
    });
  });
}
