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
    Future<void> Function() change,
  ) async {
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
                set: set,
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
}
