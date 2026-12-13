// Settings → Training goal (docs/COACH.md § 15): the dialog saves the
// picked goal, and the rep-range line says when the goal moved the range.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_goal.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/providers/coach_provider.dart';
import 'package:gym_app/providers/user_provider.dart';
import 'package:gym_app/widgets/coach/coach_goal_picker.dart';
import 'package:provider/provider.dart';

class _User extends UserProvider {
  CoachGoal goal = CoachGoal.balanced;

  @override
  CoachGoal get coachGoal => goal;

  @override
  Future<void> updateCoachGoal(CoachGoal goal) async {
    this.goal = goal;
    notifyListeners();
  }
}

Future<_User> _pump(
  WidgetTester tester,
  Widget Function(BuildContext) builder, {
  Locale? locale,
  CoachGoal coachGoal = CoachGoal.balanced,
}) async {
  final user = _User();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<UserProvider>.value(value: user),
        ChangeNotifierProvider(
          create: (_) =>
              CoachProvider()
                ..update(unit: 'kg', defaultBarWeightKg: 20, goal: coachGoal),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: builder)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return user;
}

void main() {
  testWidgets('the dialog saves the picked goal', (tester) async {
    final user = await _pump(
      tester,
      (context) => TextButton(
        onPressed: () => showCoachGoalDialog(context),
        child: const Text('open'),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Training goal'), findsOneWidget);
    expect(
      find.text('Follows the rep ranges you already use.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Maintain'));
    await tester.pumpAndSettle();
    expect(find.text('Training goal'), findsNothing);
    expect(user.goal, CoachGoal.maintain);
  });

  testWidgets('the range line names the goal that moved it', (tester) async {
    await _pump(
      tester,
      (context) => Column(
        children: [
          Text(
            coachRangeText(
              context,
              const RepRange(4, 6, learned: true, usualHi: 8),
            ),
          ),
          Text(coachRangeText(context, const RepRange(6, 8, learned: true))),
          Text(
            coachRangeText(
              context,
              const RepRange(
                8,
                12,
                learned: true,
                usualHi: 16,
                bothSides: true,
              ),
            ),
          ),
        ],
      ),
      coachGoal: CoachGoal.strength,
    );
    expect(
      find.text('Rep range 4–6 for your goal (Strength), your usual top is 8'),
      findsOneWidget,
    );
    expect(
      find.text('Rep range 6–8, learned from your sessions'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Rep range 8–12 for your goal (Strength), 4–6 a side, '
        'your usual top is 16',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Italian', (tester) async {
    await _pump(
      tester,
      (context) => Text(
        coachRangeText(
          context,
          const RepRange(8, 10, learned: true, usualHi: 8),
        ),
      ),
      locale: const Locale('it'),
      coachGoal: CoachGoal.size,
    );
    expect(
      find.text(
        'Ripetizioni 8–10 per il tuo obiettivo (Massa), di solito arrivi a 8',
      ),
      findsOneWidget,
    );
  });
}
