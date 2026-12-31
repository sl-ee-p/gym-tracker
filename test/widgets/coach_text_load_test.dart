// Plan 5 B2: how the coach writes a bodyweight or assisted load.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/l10n/app_localizations.dart';
import 'package:gym_app/widgets/coach/coach_text.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final it = lookupAppLocalizations(const Locale('it'));

  test('external weights read as before', () {
    expect(CoachText(en, 'kg').weight(92.5), '92.5 kg');
  });

  test('bodyweight: BW, BW + added; steps stay plain', () {
    final t = CoachText(en, 'kg', loadType: LoadType.bodyweight);
    expect(t.weight(0), 'BW');
    expect(t.weight(10), 'BW + 10 kg');
    expect(t.amount(2.5), '2.5 kg');
    expect(
      CoachText(it, 'kg', loadType: LoadType.bodyweight).weight(10),
      'Corpo + 10 kg',
    );
  });

  test('assisted: BW − assistance', () {
    final t = CoachText(en, 'lbs', loadType: LoadType.assisted);
    expect(t.weight(25), 'BW − 25 lbs');
    expect(t.weight(0), 'BW');
  });

  test('the new reasons have text', () {
    final t = CoachText(en, 'kg', loadType: LoadType.bodyweight);
    expect(
      t.reason(const CoachReason(CoachReasonCode.bodyweightMoreReps,
          reps: 10, target: 11, sessions: 15)),
      '10 reps on every set: aim for 11. Weight goes on once you reach 15.',
    );
    expect(
      t.reason(const CoachReason(CoachReasonCode.assistanceDone)),
      en.coachReasonAssistanceDone,
    );
  });


  test('a deload week says 10% lighter only when something comes off', () {
    const lighter = CoachReason(CoachReasonCode.deloadWeek,
        days: 3, weight: 60, percent: 0.1);
    const same = CoachReason(CoachReasonCode.deloadWeek, days: 3, weight: 20);
    expect(CoachText(en, 'kg').reason(lighter), contains('10% lighter'));
    expect(
      CoachText(en, 'kg').reason(same),
      allOf(contains('same weight, fewer reps'), isNot(contains('10%'))),
    );
    expect(
      CoachText(it, 'kg').reason(same),
      allOf(contains('stesso peso, meno ripetizioni'), isNot(contains('10%'))),
    );
  });

  test('a break without a lighter weight, and ratings that were only logged',
      () {
    const back = CoachReason(CoachReasonCode.welcomeBack, days: 20);
    expect(
      CoachText(en, 'kg').reason(back),
      en.coachReasonWelcomeBackReps(20),
    );
    expect(CoachText(it, 'kg').reason(back), contains('meno ripetizioni'));

    const harder = CoachReason(CoachReasonCode.feedbackAdjusted,
        reps: 0, sessions: 4, direction: 1);
    const easier = CoachReason(CoachReasonCode.feedbackAdjusted,
        reps: 0, sessions: 4, direction: -1);
    expect(CoachText(en, 'kg').reason(harder), en.coachReasonLoggedHarder);
    expect(CoachText(it, 'kg').reason(easier), it.coachReasonLoggedEasier);
  });
}
