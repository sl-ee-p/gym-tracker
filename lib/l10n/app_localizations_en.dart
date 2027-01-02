// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get coachTitle => 'Coach';

  @override
  String get coachStatusBaseline => 'Baseline';

  @override
  String get coachStatusProgressing => 'Progressing';

  @override
  String get coachStatusHolding => 'Holding';

  @override
  String get coachStatusStalled => 'Stalled';

  @override
  String get coachStatusDeloading => 'Deload';

  @override
  String get coachEstimatedOneRepMax => 'Estimated 1RM';

  @override
  String get coachLastTopSet => 'Last top set';

  @override
  String coachChangeUp(String percent, String span) {
    return '+$percent% in $span';
  }

  @override
  String coachChangeDown(String percent, String span) {
    return '−$percent% in $span';
  }

  @override
  String coachChangeFlat(String span) {
    return 'Flat over $span';
  }

  @override
  String coachSpanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String coachSpanWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String coachPlatesPerSide(String plates) {
    return '$plates per side';
  }

  @override
  String get coachPlatesEmptyBar => 'Empty bar';

  @override
  String get coachWarmupChip => 'Warm-up sets';

  @override
  String get coachNextSession => 'Next session';

  @override
  String coachWeightTimesReps(String weight, String reps) {
    return '$weight × $reps';
  }

  @override
  String coachRepsRange(int min, int max) {
    return '$min–$max';
  }

  @override
  String coachSecondSet(int reps) {
    return 'Set 2: aim for $reps+';
  }

  @override
  String coachRepRangeLearned(int min, int max) {
    return 'Rep range $min–$max, learned from your sessions';
  }

  @override
  String get coachRepRangeBlock =>
      'This week’s reps come from your linear block';

  @override
  String coachRepRangeOwn(int min, int max) {
    return 'Rep range $min–$max, set by you';
  }

  @override
  String coachRepRangeOwnBothSides(int min, int max, int sideMin, int sideMax) {
    return 'Rep range $min–$max, set by you: $sideMin–$sideMax a side';
  }

  @override
  String coachTargetAtRpe(String target, String rpe) {
    return '$target at RPE $rpe';
  }

  @override
  String coachRepRangeDefault(int min, int max) {
    return 'Rep range $min–$max until you have 3 sessions';
  }

  @override
  String coachWeightStepLearned(String step) {
    return 'Weight step $step, from the weights you use';
  }

  @override
  String coachWeightStepPlates(String step) {
    return 'Weight step $step, the smallest plate pair';
  }

  @override
  String get coachWhy => 'Why?';

  @override
  String get coachWhyTitle => 'Why this suggestion';

  @override
  String coachTrendOneRepMax(int count) {
    return 'Estimated 1RM, last $count sessions';
  }

  @override
  String coachTrendIndex(int count) {
    return 'Strength trend, last $count sessions';
  }

  @override
  String get coachTrendAverage =>
      'The line is the average of your last 3 sessions.';

  @override
  String get coachEmptyTitle => 'No sessions yet';

  @override
  String get coachEmptyBody =>
      'Log this exercise in a workout and the coach will suggest your next weight and reps.';

  @override
  String get coachBaselineTitle => 'Building your baseline';

  @override
  String coachBaselineBody(int count, int target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count of $target sessions logged.',
      one: '1 of $target sessions logged.',
    );
    return '$_temp0 Trends and stall checks start after $target.';
  }

  @override
  String get coachUnsupported =>
      'The coach works with weight × reps exercises. This one is timed, unweighted or logged without a real weight.';

  @override
  String coachStalledBanner(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return 'No progress for $_temp0';
  }

  @override
  String coachRegressedBanner(String percent) {
    return 'Recent sessions are down $percent%';
  }

  @override
  String coachDeloadAdvice(String weight, int reps, int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return 'Deload suggested: $weight × $reps for $_temp0, leaving 2–3 reps in the tank.';
  }

  @override
  String get coachStartDeload => 'Start deload';

  @override
  String get coachNotNow => 'Not now';

  @override
  String get coachUse => 'Use';

  @override
  String get coachReasonBaselineSessions =>
      'Early days: add one rep to what you did last time.';

  @override
  String coachReasonHitTopOfRange(String weight, int reps) {
    return 'Last time you hit $weight × $reps, the top of your range. Time to add weight.';
  }

  @override
  String coachReasonSecondSetShort(int target) {
    return 'Your first set reached the top of the range, but set 2 needs $target reps before the weight goes up.';
  }

  @override
  String coachReasonClimbingReps(int reps, int target) {
    return 'Last time you did $reps reps. Add one more before adding weight; your range tops out at $target.';
  }

  @override
  String coachReasonBelowRange(int reps, int target) {
    return 'Last time you did $reps reps, below your range. Keep the weight and aim for $target.';
  }

  @override
  String coachReasonOwnRangeLighter(String weight, int reps, int target) {
    return 'Last time you did $weight × $reps. Your own range starts at $target, so the weight goes down to one that fits it.';
  }

  @override
  String coachReasonBlockLight(int week, int weeks) {
    return 'Week $week of $weeks of your linear block: a light one, with a rep to spare.';
  }

  @override
  String coachReasonBlockBest(int week, int weeks) {
    return 'Week $week of $weeks of your linear block: as good as your best of late.';
  }

  @override
  String coachReasonBlockPeak(int week, int weeks) {
    return 'Week $week of $weeks of your linear block: the heavy one. Try for a rep more than your best.';
  }

  @override
  String get coachReasonBlockShort =>
      'Two sessions in a row fell short, so the rest of the block is a step lighter.';

  @override
  String coachReasonBlockDone(String weight) {
    return 'Your linear block is over, after $weight for a few reps. At your usual reps, this is what that strength is worth.';
  }

  @override
  String coachReasonMissedTwice(int target) {
    return 'Two sessions in a row under $target reps at this weight. Drop one step and build back up.';
  }

  @override
  String coachReasonBigStepRepsFirst(String step, int target) {
    return 'The next weight is a big jump ($step), so build up to $target reps first.';
  }

  @override
  String coachReasonStalled(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return 'No new best in $_temp0.';
  }

  @override
  String coachReasonRegressed(String percent) {
    return 'Your recent sessions are $percent% below your best at this weight.';
  }

  @override
  String coachReasonDeloadContinue(int sessions, int target) {
    return 'Deload session $sessions of $target done. Keep this one light too.';
  }

  @override
  String coachReasonDeloadDone(String weight) {
    return 'Deload done. Restart just under your previous $weight.';
  }

  @override
  String coachReasonLightSessionIgnored(String weight) {
    return 'Your last session ($weight) looked like a light day, so the suggestion builds on the one before.';
  }

  @override
  String coachReasonWelcomeBack(int days, String percent) {
    return '$days days since you last trained this, so start $percent% lighter.';
  }

  @override
  String coachReasonWelcomeBackReps(int days) {
    return '$days days since you last trained this, so start with fewer reps.';
  }

  @override
  String get coachRowTopSet => 'Coach · top set';

  @override
  String coachRowSet(int number) {
    return 'Coach · set $number';
  }

  @override
  String get coachRowDeload => 'Coach · deload';

  @override
  String coachUseSemantics(String weight, int reps) {
    return 'Fill in $weight for $reps reps';
  }

  @override
  String get coachSettingTitle => 'Coach';

  @override
  String get coachSettingSubtitle =>
      'Suggests weights and reps from your history';

  @override
  String coachReasonFeedbackEasier(int agreeing, int sessions) {
    return 'You rated $agreeing of your last $sessions suggestions too hard, so weight now goes up only after both sets reach the top of the range.';
  }

  @override
  String coachReasonFeedbackHarder(int agreeing, int sessions) {
    return 'You rated $agreeing of your last $sessions suggestions too easy, so weight now goes up one rep short of the top of the range.';
  }

  @override
  String get coachReasonLoggedEasier =>
      'Your recent sessions and ratings show this has been hard, so weight now goes up only after both sets reach the top of the range.';

  @override
  String get coachReasonLoggedHarder =>
      'Your recent sessions and ratings show room for more, so weight now goes up one rep short of the top of the range.';

  @override
  String get coachReasonPriorEasier =>
      'You often rate other exercises too hard, so this one adds weight carefully too.';

  @override
  String get coachReasonPriorHarder =>
      'You often rate other exercises too easy, so this one adds weight sooner too.';

  @override
  String coachReasonLastTooHard(String weight, int reps) {
    return 'Last time you did $weight × $reps, the top of your range, but rated it too hard. The weight stays the same until it feels right.';
  }

  @override
  String coachReasonLastTooEasy(String weight, int reps) {
    return 'Last time you did $weight × $reps and rated it too easy, so the weight goes up now.';
  }

  @override
  String coachRateQuestion(String target) {
    return 'How did $target feel?';
  }

  @override
  String get coachRateTooEasy => 'Too easy';

  @override
  String get coachRateRight => 'About right';

  @override
  String get coachRateTooHard => 'Too hard';

  @override
  String get coachRateTooEasyInline => 'too easy';

  @override
  String get coachRateRightInline => 'about right';

  @override
  String get coachRateTooHardInline => 'too hard';

  @override
  String coachRateSemantics(String target, String rating) {
    return 'Rate $target as $rating';
  }

  @override
  String coachRatedNoted(String rating) {
    return 'Noted: $rating. The coach uses it from your next session.';
  }

  @override
  String get coachRateChange => 'Change';

  @override
  String get coachConfidenceHigh => 'High confidence';

  @override
  String get coachConfidenceModerate => 'Moderate confidence';

  @override
  String get coachConfidenceLow => 'Low confidence';

  @override
  String coachConfidenceLine(String level, String reasons) {
    return '$level: $reasons.';
  }

  @override
  String get coachConfidenceUnsupported => 'nothing to go on yet';

  @override
  String coachConfidenceBaseline(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return 'only $_temp0 logged so far';
  }

  @override
  String coachConfidenceWelcomeBack(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0 off, so the start is a careful guess';
  }

  @override
  String get coachConfidenceLoggingChanged =>
      'the numbers jumped, as if you now log this exercise differently';

  @override
  String coachConfidenceSessions(int sessions, int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return '$_temp0 in the last $weeks weeks';
  }

  @override
  String coachConfidenceLongGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'last trained $_temp0 ago';
  }

  @override
  String coachConfidenceBodyWeightOld(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'your last weigh-in is $_temp0 old';
  }

  @override
  String get coachConfidenceBodyWeightUndated =>
      'no weigh-in logged, so it uses the weight in your profile';

  @override
  String get coachConfidenceRatingDisagrees =>
      'your last rating and the reps you did point different ways';

  @override
  String get coachLearnedTitle => 'What the coach learned';

  @override
  String get coachLearnedNone =>
      'After your sets, rate the suggestion (too easy, about right or too hard) and the coach tunes itself to you.';

  @override
  String coachLearnedCareful(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings of this exercise',
      one: '1 rating of this exercise',
    );
    return '$_temp0 so far. Weight goes up more carefully for you.';
  }

  @override
  String coachLearnedStandard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings of this exercise',
      one: '1 rating of this exercise',
    );
    return '$_temp0 so far. Not a clear lean either way yet, so the standard rules apply; your latest rating still counts.';
  }

  @override
  String coachLearnedPush(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings of this exercise',
      one: '1 rating of this exercise',
    );
    return '$_temp0 so far. Weight goes up sooner for you.';
  }

  @override
  String coachLearnedContext(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
    );
    return 'Your sets after other work for the same muscles were $percent% weaker per set, over $_temp0.';
  }

  @override
  String coachLearnedReadinessLess(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-ins',
      one: '1 check-in',
    );
    return 'On low days you lifted $percent% less, $_temp0.';
  }

  @override
  String coachLearnedReadinessMore(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-ins',
      one: '1 check-in',
    );
    return 'On low days you lifted $percent% more, $_temp0.';
  }

  @override
  String coachLearnedReadinessSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-ins',
      one: '1 check-in',
    );
    return 'On low days you lifted about the same, $_temp0.';
  }

  @override
  String get coachTunedToRatings => 'Tuned to your ratings';

  @override
  String coachReasonMissedEaseOff(int reps, int target) {
    return 'Last time you did $reps reps, under your target of $target. Your ratings say ease off, so drop one step and build back up.';
  }

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageItalian => 'Italiano';

  @override
  String coachRowSetOptional(int number) {
    return 'Coach · set $number (optional)';
  }

  @override
  String coachRepsAtLeast(int reps) {
    return '$reps+';
  }

  @override
  String coachSetOnPlan(int set) {
    return 'Set $set went to plan, so keep going.';
  }

  @override
  String coachSetFatigue(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps reps',
      one: '1 rep',
    );
    return 'Set $set: $_temp0. Same weight, minus your usual drop.';
  }

  @override
  String coachSetFatigueLighter(int target) {
    String _temp0 = intl.Intl.pluralLogic(
      target,
      locale: localeName,
      other: '$target reps',
      one: '1 rep',
    );
    return 'At this weight the next set would only reach about $_temp0, so go lighter.';
  }

  @override
  String coachSetFeltEasy(int set) {
    return 'Set $set felt easy: stay here and go for the top of the range.';
  }

  @override
  String coachSetStepUp(int set) {
    return 'Set $set felt easy, so undo today\'s cautious cut.';
  }

  @override
  String coachSetFeltHard(int set) {
    return 'Set $set felt harder than usual, so expect one rep less.';
  }

  @override
  String coachSetShortHold(int set, int reps, int target) {
    return 'Set $set got $reps of $target: same weight, a realistic target.';
  }

  @override
  String coachSetShortLighter(int set, int reps, int target) {
    return 'Set $set got $reps of $target, so go lighter.';
  }

  @override
  String coachSetFailedHold(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps reps',
      one: '1 rep',
    );
    return 'Set $set stopped at $_temp0. Rest longer and keep the weight.';
  }

  @override
  String coachSetFailedLighter(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps reps',
      one: '1 rep',
    );
    return 'Set $set stopped at $_temp0, so go lighter and rest longer.';
  }

  @override
  String get coachWhySetTitle => 'Why this set';

  @override
  String get coachSessionPlanTitle => 'Today\'s plan';

  @override
  String coachSetStepDownWhy(String step, String weight) {
    return '$step lighter, to $weight.';
  }

  @override
  String coachSetStepUpWhy(String weight) {
    return 'Back up to $weight.';
  }

  @override
  String coachFatigueLearned(int count, String drop) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'about $drop reps',
      one: 'about 1 rep',
    );
    return 'On this lift you usually lose $_temp0 from one set to the next.';
  }

  @override
  String coachFatigueDefault(int count, String drop) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'about $drop reps',
      one: 'about 1 rep',
    );
    return 'Not enough history yet, so the coach assumes you lose $_temp0 per set.';
  }

  @override
  String coachUsualSets(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets working sets',
      one: '1 working set',
    );
    return 'You usually do $_temp0 on this lift.';
  }

  @override
  String coachSetsDoneWhy(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'That makes your usual $sets sets',
      one: 'That was your usual set',
    );
    return '$_temp0; one more is optional.';
  }

  @override
  String coachRestOwnWhy(String time) {
    return 'Your own rest for this exercise: $time.';
  }

  @override
  String coachRestWhy(String time) {
    return 'Suggested rest: $time. Multi-joint lifts and hard sets get longer.';
  }

  @override
  String coachRestButton(String time) {
    return 'Rest $time';
  }

  @override
  String coachRestSemantics(String time) {
    return 'Start a $time rest timer';
  }

  @override
  String coachRpeChip(int set) {
    return 'Set $set RPE';
  }

  @override
  String coachRpeChipValue(int set, String rpe) {
    return 'Set $set · RPE $rpe';
  }

  @override
  String get coachTabOffTitle => 'Coach is off';

  @override
  String get coachTabOffBody =>
      'Turn it on in Settings to get a pick for your next workout and a status board for your lifts.';

  @override
  String get coachTabOpenSettings => 'Open Settings';

  @override
  String get coachNextWorkout => 'Next workout';

  @override
  String coachNextLastDone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: 'yesterday',
      zero: 'today',
    );
    return 'Last done $_temp0';
  }

  @override
  String get coachNextNotRecent => 'Not done in the last 8 weeks';

  @override
  String coachNextRested(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Its muscles have rested $_temp0 on average';
  }

  @override
  String get coachNextNoTarget => 'No target yet';

  @override
  String get coachNextOrder => 'These weights assume this order of exercises.';

  @override
  String coachNextMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more exercises',
      one: '+1 more exercise',
    );
    return '$_temp0';
  }

  @override
  String get coachNextStart => 'Start workout';

  @override
  String get coachNextContinue => 'Continue workout';

  @override
  String get coachNextNoTemplatesTitle => 'No templates yet';

  @override
  String get coachNextNoTemplatesBody =>
      'Save your workouts as templates and the coach will pick which one to train next.';

  @override
  String get coachNextOpenTemplates => 'Open templates';

  @override
  String get coachBoardTitle => 'Your lifts';

  @override
  String get coachBoardSubtitle =>
      'Trained in the last 8 weeks, what needs attention first';

  @override
  String get coachBoardEmpty =>
      'Lifts you train with weight and reps show up here.';

  @override
  String get coachStatusDeloadDue => 'Deload due';

  @override
  String get coachStatusWelcomeBack => 'Back from a break';

  @override
  String coachBoardChangeUp(String percent) {
    return '+$percent%';
  }

  @override
  String coachBoardChangeDown(String percent) {
    return '−$percent%';
  }

  @override
  String get progressLogWeight => 'Log weight';

  @override
  String get coachNextStartFailed => 'Could not start the workout.';

  @override
  String get coachReviewTitle => 'This week';

  @override
  String coachReviewWeekOf(String date, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: 'last day',
    );
    return 'Week of $date · $_temp0';
  }

  @override
  String get coachReviewWorkouts => 'Workouts';

  @override
  String coachReviewUsually(String count) {
    return 'usually $count';
  }

  @override
  String get coachReviewNewBests => 'New bests';

  @override
  String get coachReviewStalled => 'Stalled lifts';

  @override
  String get coachReviewNoHistory =>
      'The review compares this week with your usual once you\'ve trained in two of the last four weeks.';

  @override
  String coachReviewDeloadLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count deload weeks aren\'t counted in your usual.',
      one: 'A deload week isn\'t counted in your usual.',
    );
    return '$_temp0';
  }

  @override
  String get coachReviewAllGood => 'Nothing to adjust this week.';

  @override
  String get coachReviewGroupsTitle => 'Sets per muscle group';

  @override
  String coachReviewGroupSets(int sets, String usual) {
    return '$sets / $usual';
  }

  @override
  String get coachReviewGuideline =>
      'A common guideline is 10–20 sets a week per muscle group. Your own usual matters more.';

  @override
  String get coachReviewShowAll => 'Show all';

  @override
  String get coachReviewShowLess => 'Show less';

  @override
  String coachReviewRecord(String exercise, String set) {
    return 'New best · $exercise $set';
  }

  @override
  String coachReviewVolumeTitle(String group) {
    return '$group is behind this week';
  }

  @override
  String coachReviewVolumeBody(int sets, String usual) {
    return '$sets of your usual $usual sets so far';
  }

  @override
  String coachReviewAlso(String groups) {
    return 'Also behind: $groups';
  }

  @override
  String coachReviewSessionsTitle(int done, String usual) {
    return '$done of your usual $usual workouts';
  }

  @override
  String coachReviewSessionsBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left this week',
      one: 'Today is the last day of the week',
    );
    return '$_temp0';
  }

  @override
  String coachReviewDeloadTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lifts are due a deload',
      one: '1 lift is due a deload',
    );
    return '$_temp0';
  }

  @override
  String coachReviewDeloadBody(String exercise, int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessions',
      one: '1 session',
    );
    return '$exercise has stalled for $_temp0';
  }

  @override
  String coachReviewRepeat(String date) {
    return 'Repeat the $date workout';
  }

  @override
  String coachReviewRepeatNamed(String name, String date) {
    return 'Repeat $name ($date)';
  }

  @override
  String coachReviewStartTemplate(String template) {
    return 'Start $template';
  }

  @override
  String coachReviewOpenExercise(String exercise) {
    return 'Open $exercise';
  }

  @override
  String get coachReviewDismiss => 'Hide until next week';

  @override
  String coachReasonDeloadWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'last day',
    );
    return 'Deload week, $_temp0: 10% lighter, about a third fewer sets, 2–3 reps in the tank.';
  }

  @override
  String coachReasonDeloadWeekReps(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'last day',
    );
    return 'Deload week, $_temp0: same weight, fewer reps, about a third fewer sets, 2–3 reps in the tank.';
  }

  @override
  String coachReasonDeloadWeekDone(String weight) {
    return 'Deload week done. Back to $weight.';
  }

  @override
  String get coachDeloadWeekTitle => 'Deload week';

  @override
  String coachDeloadWeekBody(String date) {
    return 'Every lift 10% lighter, about a third fewer sets, 2–3 reps in the tank. Normal progression resumes on $date.';
  }

  @override
  String get coachDeloadWeekEnd => 'End deload week';

  @override
  String get coachDeloadWeekEndTitle => 'End the deload week today?';

  @override
  String get coachDeloadWeekEndBody =>
      'From today the coach goes back to normal progression.';

  @override
  String get coachDeloadWeekEndConfirm => 'End it';

  @override
  String coachDeloadAdviceTitle(int stalled, int main) {
    return '$stalled of your $main main lifts have stalled';
  }

  @override
  String coachDeloadAdviceBody(String lifts) {
    return '$lifts. A week 10% lighter, with about a third fewer sets, usually gets them moving again.';
  }

  @override
  String get coachDeloadAdviceStart => 'Start deload week';

  @override
  String get coachDeloadStripLabel => 'Deload days, then back to normal';

  @override
  String get coachReasonReadinessSleep =>
      'Slept badly, so start one step lighter.';

  @override
  String get coachReasonReadinessSoreness =>
      'Still sore, so start one step lighter.';

  @override
  String get coachReasonReadinessEnergy =>
      'Low on energy, so start one step lighter.';

  @override
  String get coachReasonReadinessSeveral =>
      'A rough day, so start one step lighter.';

  @override
  String coachReasonReadinessIgnored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count so far',
      one: '1 so far',
    );
    return 'Not your best day, but your low days usually go fine ($_temp0), so the plan stays.';
  }

  @override
  String coachReasonContextLighter(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '1 set',
    );
    return 'One step lighter: $_temp0 for the same muscles before this today, $last in the session it builds on.';
  }

  @override
  String coachReasonContextHeavier(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '1 set',
      zero: 'no sets',
    );
    return 'One step heavier: $_temp0 for the same muscles before this today, $last in the session it builds on.';
  }

  @override
  String coachReasonContextIgnored(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '1 set',
      zero: 'No sets',
    );
    return '$_temp0 for the same muscles before this today, $last in the session it builds on. That doesn\'t call for another weight, so the plan stays.';
  }

  @override
  String get readinessTitle => 'How do you feel today?';

  @override
  String get readinessSubtitle =>
      'Three taps. On a rough day the coach starts you one step lighter.';

  @override
  String get readinessSleep => 'Sleep';

  @override
  String get readinessSleepBad => 'Poorly';

  @override
  String get readinessSleepOk => 'OK';

  @override
  String get readinessSleepGood => 'Well';

  @override
  String get readinessSoreness => 'Soreness';

  @override
  String get readinessSorenessBad => 'Very sore';

  @override
  String get readinessSorenessOk => 'A bit';

  @override
  String get readinessSorenessGood => 'Fresh';

  @override
  String get readinessEnergy => 'Energy';

  @override
  String get readinessEnergyBad => 'Low';

  @override
  String get readinessEnergyOk => 'OK';

  @override
  String get readinessEnergyGood => 'High';

  @override
  String get readinessSkip => 'Skip';

  @override
  String get readinessSave => 'Save';

  @override
  String get readinessSettingTitle => 'Ask how I feel before workouts';

  @override
  String get readinessSettingSubtitle =>
      'Sleep, soreness, energy: a rough day starts one step lighter';

  @override
  String get coachResetTitle => 'Reset what the coach learned';

  @override
  String get coachResetAllSubtitle => 'Deletes your ratings of its suggestions';

  @override
  String get coachResetConfirmTitle => 'Reset what the coach learned?';

  @override
  String coachResetExerciseBody(int count, String exercise) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings',
      one: 'rating',
    );
    return 'Your $_temp0 of the suggestions for $exercise will be deleted, and the coach goes back to its standard rules for it. Your workouts stay. Settings → Backups can undo this for 7 days.';
  }

  @override
  String coachResetAllBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ratings',
      one: '1 rating',
    );
    return 'All $_temp0 of the coach\'s suggestions will be deleted, and it goes back to its standard rules. Your workouts and check-ins stay. Settings → Backups can undo this for 7 days.';
  }

  @override
  String get coachResetNothing =>
      'No ratings yet: the coach is on its standard rules.';

  @override
  String get coachResetConfirm => 'Reset';

  @override
  String get coachResetDone => 'The coach starts fresh.';

  @override
  String coachResetFailed(String error) {
    return 'The reset failed, nothing was changed: $error';
  }

  @override
  String get appLoading => 'Loading PlateLog...';

  @override
  String get appInitFailed => 'Failed to initialize app';

  @override
  String get appInitRestart => 'Please restart the application';

  @override
  String get safeModeTitle => 'PlateLog couldn’t update its data';

  @override
  String get safeModeBody =>
      'This version of the app needed to update how your data is stored, and the update failed. Your data was put back exactly as it was, so nothing is lost. Export the database file to keep a copy, and send the error below to the developer. Updating the app again may fix it.';

  @override
  String get safeModeBodyOpen =>
      'PlateLog couldn’t open the file that holds your data. It was left as it is. Export it to keep a copy, and send the error below to the developer.';

  @override
  String get safeModeExport => 'Export database file';

  @override
  String safeModeExported(String location) {
    return 'Saved to $location';
  }

  @override
  String get safeModeCopyError => 'Copy the error';

  @override
  String get safeModeCopied => 'Error copied';

  @override
  String get commonRetry => 'Retry';

  @override
  String get navHome => 'Home';

  @override
  String get navWorkout => 'Workout';

  @override
  String get navExercises => 'Exercises';

  @override
  String get navProgress => 'Progress';

  @override
  String get homeCustomise => 'Customise home';

  @override
  String homeWelcome(String name) {
    return 'Welcome back, $name!';
  }

  @override
  String homeCurrentWeight(String weight) {
    return 'Current weight: $weight';
  }

  @override
  String get homeActiveWorkout => 'Active Workout';

  @override
  String get homeWorkoutInProgress => 'Workout in Progress';

  @override
  String homeDuration(String duration) {
    return 'Duration: $duration';
  }

  @override
  String get commonContinueWorkout => 'Continue Workout';

  @override
  String get homeReady => 'Ready to work out?';

  @override
  String get homeReadyBody =>
      'Start a new workout session to track your progress.';

  @override
  String get commonStartWorkout => 'Start Workout';

  @override
  String get homeQuickActions => 'Quick Actions';

  @override
  String get homeLogWeight => 'Log Weight';

  @override
  String get shortcutFood => 'Add food';

  @override
  String get homeViewProgress => 'View Progress';

  @override
  String get homeBrowseExercises => 'Browse Exercises';

  @override
  String get commonSettings => 'Settings';

  @override
  String get commonTemplates => 'Templates';

  @override
  String get homeRecentWorkouts => 'Recent Workouts';

  @override
  String get commonWorkoutUnnamed => 'Workout';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '${hours}h ${minutes}m';
  }

  @override
  String durationMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String get commonToday => 'Today';

  @override
  String get commonYesterday => 'Yesterday';

  @override
  String commonDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get homeEmptyTitle => 'Your home screen is empty';

  @override
  String get homeEmptyBody =>
      'Every section is hidden. Turn some back on to see them here.';

  @override
  String get workoutOptions => 'Workout options';

  @override
  String get workoutComplete => 'Complete Workout';

  @override
  String get workoutCancel => 'Cancel Workout';

  @override
  String get workoutNoneActive => 'No Active Workout';

  @override
  String get workoutNoneActiveBody =>
      'Start a new workout to begin tracking your exercises';

  @override
  String get workoutStartFromTemplate => 'Start from Template';

  @override
  String get workoutAddExerciseTooltip => 'Add exercise';

  @override
  String get workoutAddSupersetTooltip => 'Add superset';

  @override
  String workoutExerciseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises',
      one: '1 exercise',
    );
    return '$_temp0';
  }

  @override
  String workoutSetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '1 set',
    );
    return '$_temp0';
  }

  @override
  String get workoutEmptyTitle => 'Add your first exercise';

  @override
  String get workoutEmptyBody => 'Tap the + button to get started';

  @override
  String get workoutAddFirstExercise => 'Add First Exercise';

  @override
  String get workoutSuperset => 'Superset';

  @override
  String get restTimerTitle => 'Rest Timer';

  @override
  String workoutSetSaveFailed(String error) {
    return 'Could not save the set: $error';
  }

  @override
  String workoutSetDeleteFailed(String error) {
    return 'Could not delete the set: $error';
  }

  @override
  String workoutFinishFailed(String error) {
    return 'Could not finish the workout: $error';
  }

  @override
  String get workoutDiscardEmptyTitle => 'Finish an empty workout?';

  @override
  String get workoutDiscardEmptyBody =>
      'This workout has no sets. Discard it, or keep logging?';

  @override
  String get workoutDiscard => 'Discard';

  @override
  String templatesDeleteFailed(String error) {
    return 'Could not delete the template: $error';
  }

  @override
  String commonSaveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String workoutWarmupsFailed(String error) {
    return 'Could not log the warm-ups: $error';
  }

  @override
  String get workoutCompleteConfirm =>
      'Are you sure you want to complete this workout?';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get workoutCompleteConfirmButton => 'Complete';

  @override
  String get workoutBackupFailed =>
      'Automatic backup failed — your workout is saved.';

  @override
  String get commonDetails => 'Details';

  @override
  String get workoutBackupFailedTitle => 'Backup failed';

  @override
  String workoutBackupShrank(String what) {
    return 'This backup holds far less than the last one: $what. Every older backup was kept. See Settings → Backups.';
  }

  @override
  String workoutBackfillHeader(String date, String time) {
    return 'Logging $date, $time';
  }

  @override
  String get workoutBackfillDuration => 'How long it took';

  @override
  String get workoutBackfillMinutes => 'min';

  @override
  String get commonUnknownError => 'Unknown error';

  @override
  String get commonOk => 'OK';

  @override
  String get workoutCancelConfirm =>
      'Are you sure you want to cancel this workout? All progress will be lost.';

  @override
  String get workoutKeep => 'Keep Workout';

  @override
  String get workoutAddExercise => 'Add Exercise';

  @override
  String workoutExerciseAdded(String exercise) {
    return '$exercise added to workout';
  }

  @override
  String get workoutAddSuperset => 'Add Superset';

  @override
  String workoutSupersetAdded(int count) {
    return '$count exercises added as a superset';
  }

  @override
  String get workoutGroupWith => 'Group with…';

  @override
  String setRpeValue(String value) {
    return 'RPE $value';
  }

  @override
  String get setAdd => 'Add Set';

  @override
  String get setRpe => 'RPE';

  @override
  String get setWarmup => 'Warm-up';

  @override
  String get setWeight => 'Weight';

  @override
  String get plateCalculatorTitle => 'Plate calculator';

  @override
  String get validationRequired => 'Required';

  @override
  String get validationInvalid => 'Invalid';

  @override
  String get setReps => 'Reps';

  @override
  String lastSessionAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days ago',
      one: 'yesterday',
      zero: 'today',
    );
    return 'Last time · $_temp0';
  }

  @override
  String lastSessionOn(String date) {
    return 'Last time · $date';
  }

  @override
  String get setPartialsShort => 'Part.';

  @override
  String get setPartials => 'Partials';

  @override
  String get setMinutes => 'Minutes';

  @override
  String get setSeconds => 'Seconds';

  @override
  String get validationMax59 => 'Max 59';

  @override
  String get setNotesOptional => 'Notes (optional)';

  @override
  String get setNoteChip => 'Note';

  @override
  String setSameAsLast(String weight) {
    return 'Same as last: $weight';
  }

  @override
  String setLastTime(String weight) {
    return 'Last time: $weight';
  }

  @override
  String get lastSessionFill => 'Copy to the fields';

  @override
  String setNextExercise(String exercise) {
    return 'Next: $exercise';
  }

  @override
  String get oddSetTitle => 'Is that right?';

  @override
  String oddSetMost(String most) {
    return 'The most on this exercise so far: $most';
  }

  @override
  String get oddSetCorrect => 'Correct it';

  @override
  String setRestStarted(String time) {
    return 'Rest started: $time';
  }

  @override
  String get setStepOneRep => '1 rep';

  @override
  String setStepLess(String field, String amount) {
    return '$field: $amount less';
  }

  @override
  String setStepMore(String field, String amount) {
    return '$field: $amount more';
  }

  @override
  String get commonClear => 'Clear';

  @override
  String setQuickRest(int seconds) {
    return 'Quick Rest (${seconds}s)';
  }

  @override
  String get setAdded => 'Set added successfully!';

  @override
  String get setStartRest => 'Start Rest Timer';

  @override
  String setsSupersetPosition(int position, int size) {
    return 'Superset $position/$size';
  }

  @override
  String get setsExerciseOptions => 'Exercise options';

  @override
  String get setsSeeStats => 'See stats';

  @override
  String get setsAddWarmups => 'Add warm-up sets';

  @override
  String get setsRemoveFromSuperset => 'Remove from superset';

  @override
  String get setsRemoveFromWorkout => 'Remove from workout';

  @override
  String get setsColumnSet => 'Set';

  @override
  String get setsColumnDuration => 'Duration';

  @override
  String get setsNone => 'No sets recorded yet';

  @override
  String get setsSetOptions => 'Set options';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonDelete => 'Delete';

  @override
  String get setsNewBest => 'New best';

  @override
  String get setsDeleteTitle => 'Delete Set';

  @override
  String setsDeleteBody(int number) {
    return 'Are you sure you want to delete set $number?';
  }

  @override
  String get setsRemoveExerciseTitle => 'Remove Exercise';

  @override
  String setsRemoveExerciseBody(String exercise) {
    return 'Remove $exercise from this workout?';
  }

  @override
  String get commonRemove => 'Remove';

  @override
  String durationSeconds(int seconds) {
    return '${seconds}s';
  }

  @override
  String get restResume => 'Resume';

  @override
  String get commonClose => 'Close';

  @override
  String restKeepFor(String time, String exercise) {
    return 'Keep $time for $exercise';
  }

  @override
  String restOwnFor(String exercise) {
    return 'Your rest for $exercise';
  }

  @override
  String get restStart => 'Start Timer';

  @override
  String get restAlertBlocked =>
      'Notifications are off: no alert outside the app.';

  @override
  String get restAlertLate =>
      'Outside the app, the alert can come late or be missed.';

  @override
  String get restAlertAllow => 'Allow';

  @override
  String get restCloseKeepsRunning => 'Close (timer keeps running)';

  @override
  String get restChangeTime => 'Change time';

  @override
  String get restPause => 'Pause';

  @override
  String get restStop => 'Stop rest';

  @override
  String get restComplete => 'Rest Complete!';

  @override
  String restFinishedBody(String duration) {
    return '$duration rest finished';
  }

  @override
  String get commonDone => 'Done';

  @override
  String get restStartNew => 'Start New Timer';

  @override
  String get rpeTitle => 'Effort (RPE)';

  @override
  String get rpeHint => '10 = nothing left · 9 = one more rep · 8 = two more';

  @override
  String get restFinished => 'Rest finished';

  @override
  String get restDone => 'Rest done!';

  @override
  String get settingsPounds => 'Pounds (lbs)';

  @override
  String get settingsWidgetBody =>
      'Add your weekly goal and 12-week grid to the home screen';

  @override
  String get commonAdd => 'Add';

  @override
  String get settingsArtworkBody =>
      'Anatomical illustrations by Ryan Graves, licensed under CC BY 4.0';

  @override
  String settingsTimeYesterday(String clock) {
    return 'Yesterday at $clock';
  }

  @override
  String settingsTimeDate(String date, String clock) {
    return '$date at $clock';
  }

  @override
  String settingsBackupMeasurements(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count measurements',
      one: '1 measurement',
    );
    return '$_temp0';
  }

  @override
  String get exportJson => 'Everything (JSON)';

  @override
  String get exportJsonBody =>
      'every table, the format to keep for a full backup';

  @override
  String get exportSets => 'Sets (CSV)';

  @override
  String get exportSetsBody => 'one row per logged set';

  @override
  String get exportWorkouts => 'Workouts (CSV)';

  @override
  String get exportWorkoutsBody => 'one row per completed workout';

  @override
  String get exportWeight => 'Body weight (CSV)';

  @override
  String get exportWeightBody => 'one row per weight entry';

  @override
  String get exportMeasurements => 'Measurements (CSV)';

  @override
  String get exportMeasurementsBody => 'one row per body measurement';

  @override
  String get exportPdf => 'Workout report (PDF)';

  @override
  String get exportPdfBody => 'a printable history of your workouts';

  @override
  String get settingsProfile => 'Profile';

  @override
  String get settingsName => 'Name';

  @override
  String get settingsCurrentWeight => 'Current Weight';

  @override
  String get commonMoreOptions => 'More options';

  @override
  String get commonNotSet => 'Not set';

  @override
  String get settingsUnits => 'Units';

  @override
  String get settingsWeightUnit => 'Weight Unit';

  @override
  String get settingsKilograms => 'Kilograms (kg)';

  @override
  String get settingsDefaultBar => 'Default bar weight';

  @override
  String get settingsDefaultBarBody =>
      'Used by the plate calculator for exercises that don\'t set their own';

  @override
  String get settingsGoals => 'Goals';

  @override
  String get settingsWeeklyGoal => 'Weekly workout goal';

  @override
  String get settingsWeeklyGoalBody =>
      'Drives the progress ring on the home screen';

  @override
  String settingsGoalPerWeek(int goal) {
    return '$goal / week';
  }

  @override
  String get settingsTargetWeight => 'Target body weight';

  @override
  String get settingsTargetWeightBody =>
      'Tracked on the Body Weight tab and the home screen';

  @override
  String get settingsWorkoutSection => 'Workout';

  @override
  String get settingsPartials => 'Track partial reps';

  @override
  String get settingsPartialsBody =>
      'Shown on the set; not counted in volume, 1RM or records';

  @override
  String get settingsRpe => 'Track effort (RPE)';

  @override
  String get settingsRpeBody => 'Rate each set 6–10';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get settingsWorkoutReminder => 'Workout reminder';

  @override
  String get settingsWeighInReminder => 'Weigh-in reminder';

  @override
  String get settingsNotificationSound => 'Notification sound';

  @override
  String get settingsNotificationSoundBody =>
      'Reminders, and the rest timer unless it has an alert of its own. Vibration stays on.';

  @override
  String get settingsExerciseLibrary => 'Exercise Library';

  @override
  String get commonCategories => 'Categories';

  @override
  String settingsCategoriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0 · add, rename, recolour or remove';
  }

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsColours => 'Colours';

  @override
  String get commonReset => 'Reset';

  @override
  String get settingsColoursBody =>
      'The accent seeds the whole palette; the highlight is the secondary colour. Light and dark are set separately.';

  @override
  String get settingsAccentLight => 'Accent · Light';

  @override
  String get settingsHighlightLight => 'Highlight · Light';

  @override
  String get settingsAccentDark => 'Accent · Dark';

  @override
  String get settingsHighlightDark => 'Highlight · Dark';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAppVersion => 'App Version';

  @override
  String get healthTitle => 'System health';

  @override
  String get healthTileBody =>
      'Database, backups and permissions, with diagnostics to copy';

  @override
  String get healthUnknown => 'Unknown';

  @override
  String get healthSchema => 'Database version';

  @override
  String get healthDatabaseSize => 'Database size';

  @override
  String get healthFreeStorage => 'Free storage';

  @override
  String get healthCheckTitle => 'Data check';

  @override
  String get healthCheckBody =>
      'Looks for damage and leftovers in the database. It changes nothing.';

  @override
  String get healthCheckButton => 'Check';

  @override
  String get healthCheckClean => 'No problems found';

  @override
  String get healthCheckFound => 'Problems found';

  @override
  String healthCheckFailed(String error) {
    return 'The check did not finish: $error';
  }

  @override
  String get healthFindIntegrity => 'The database file is damaged';

  @override
  String healthFindSetWithoutWorkout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets without their workout',
      one: '1 set without its workout',
    );
    return '$_temp0';
  }

  @override
  String healthFindSetWithoutExercise(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets without their exercise',
      one: '1 set without its exercise',
    );
    return '$_temp0';
  }

  @override
  String healthFindGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count superset or plan entries without their workout or exercise',
      one: '1 superset or plan entry without its workout or exercise',
    );
    return '$_temp0';
  }

  @override
  String healthFindFeedback(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count coach ratings without their workout or exercise',
      one: '1 coach rating without its workout or exercise',
    );
    return '$_temp0';
  }

  @override
  String healthFindReadiness(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readiness check-ins without their workout',
      one: '1 readiness check-in without its workout',
    );
    return '$_temp0';
  }

  @override
  String healthFindTemplate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates with a missing exercise',
      one: '1 template with a missing exercise',
    );
    return '$_temp0';
  }

  @override
  String healthFindActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts in progress at once',
      one: '1 workout in progress at once',
    );
    return '$_temp0';
  }

  @override
  String healthFindFuture(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets dated in the future',
      one: '1 set dated in the future',
    );
    return '$_temp0';
  }

  @override
  String healthFindDuplicate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicate set numbers',
      one: '1 duplicate set number',
    );
    return '$_temp0';
  }

  @override
  String healthFindEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count finished workouts without sets (allowed)',
      one: '1 finished workout without sets (allowed)',
    );
    return '$_temp0';
  }

  @override
  String get healthBackupUnchecked =>
      'Written before the app checked its backups';

  @override
  String get healthCopies => 'Daily copies';

  @override
  String get healthCopiesNone => 'None yet';

  @override
  String healthCopiesValue(int recorded, int present) {
    return '$recorded on record, $present still in the folder';
  }

  @override
  String healthCopiesUnknown(int recorded) {
    return '$recorded on record; the folder could not be checked';
  }

  @override
  String healthCopiesChecking(int recorded) {
    return '$recorded on record, checking the folder…';
  }

  @override
  String get healthTrial => 'Test restore';

  @override
  String get healthTrialNever => 'Never run';

  @override
  String get healthSnapshots => 'Safety copies in the app';

  @override
  String get healthUndoNone => 'Nothing to undo';

  @override
  String get healthPhone => 'Phone';

  @override
  String get healthNotifications => 'Notifications';

  @override
  String get healthExactAlarms => 'Exact alarms';

  @override
  String get healthAllowed => 'Allowed';

  @override
  String get healthNotificationsOff => 'Blocked: no rest alerts or reminders';

  @override
  String get healthExactAlarmsOff =>
      'Not allowed: the rest alert can come late';

  @override
  String get healthOn => 'On';

  @override
  String get healthDiagnostics => 'Diagnostics';

  @override
  String get healthDiagnosticsBody =>
      'Copies exactly the text below: versions, sizes, times, check results and settings. No exercise names, workouts or notes. Nothing is sent.';

  @override
  String get healthCounts => 'Include counts';

  @override
  String get healthCountsBody =>
      'How many workouts, sets, exercises, templates and weight entries you have';

  @override
  String get healthCopy => 'Copy diagnostics';

  @override
  String get healthCopied => 'Diagnostics copied';

  @override
  String get settingsDataStorage => 'Data Storage';

  @override
  String get settingsDataStorageBody => 'Local SQLite Database';

  @override
  String get settingsInfo => 'Info';

  @override
  String get settingsHabitsWidget => 'Habits widget';

  @override
  String get settingsHabitsWidgetBody =>
      'Add today\'s habits to the home screen';

  @override
  String get settingsWidget => 'Home screen widget';

  @override
  String get settingsArtwork => 'Muscle map artwork';

  @override
  String get settingsDataManagement => 'Data Management';

  @override
  String get settingsAutoBackup => 'Automatic backup';

  @override
  String get settingsAutoBackupBody =>
      'After each workout, to Downloads/PlateLog';

  @override
  String settingsLastBackup(String time) {
    return 'Last backup: $time';
  }

  @override
  String get settingsAutoBackupOff => 'Off — only manual exports are written';

  @override
  String get backupsTitle => 'Backups';

  @override
  String get settingsBackupsBody => 'Daily copies, back up now, undo a restore';

  @override
  String get backupsNever => 'No automatic backup yet';

  @override
  String get backupsNow => 'Back up now';

  @override
  String get backupsSaved => 'Backup saved';

  @override
  String backupsFailed(String error) {
    return 'Backup failed: $error';
  }

  @override
  String backupsVerified(String time) {
    return 'Last verified backup: $time';
  }

  @override
  String backupsNotVerified(String time) {
    return 'Backup not verified: $time';
  }

  @override
  String get backupLockTitle => 'Encrypted backups';

  @override
  String get backupLockOff =>
      'Lock the backup files with a passphrase. Without one, any app that can read your Downloads can read them.';

  @override
  String get backupLockOn =>
      'On. Every new backup needs your passphrase to be opened on another phone.';

  @override
  String get backupLockMissing =>
      'The key isn’t on this phone, as after moving to a new one. No backup is written until you set a passphrase again, or turn this off.';

  @override
  String get backupLockTurnOn => 'Turn on';

  @override
  String get backupLockTurnOff => 'Turn off';

  @override
  String get backupLockChange => 'Change passphrase';

  @override
  String get backupLockNewBody =>
      'You need the passphrase to restore on another phone, or after installing the app again. Nobody can recover it: write it down somewhere safe. A few words are easy to remember and hard to guess.\n\nIt protects the backup files, not the data inside the app. The CSV, zip and PDF files you export stay readable.';

  @override
  String get backupLockChangeBody =>
      'The backups made so far still need the old passphrase.';

  @override
  String get backupLockOffConfirm =>
      'New backups will be readable by other apps again. The encrypted ones stay, and still need the passphrase.';

  @override
  String get backupLockDone =>
      'Backups are encrypted. The first one is written and checked.';

  @override
  String get backupPlainTitle => 'Delete the readable copies?';

  @override
  String backupPlainBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier files can still be read without the passphrase.',
      one: '1 earlier file can still be read without the passphrase.',
    );
    return '$_temp0 The encrypted backup has just been written and checked.\n\nFiles you exported yourself, and the copies made before a restore, stay in Download/PlateLog: delete them in the Files app if you don’t want them.';
  }

  @override
  String get backupPlainKeep => 'Keep them';

  @override
  String backupPlainLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files couldn’t be deleted.',
      one: '1 file couldn’t be deleted.',
    );
    return '$_temp0';
  }

  @override
  String get passphraseField => 'Passphrase';

  @override
  String get passphraseAgain => 'Once more';

  @override
  String get passphraseShow => 'Show';

  @override
  String get passphraseHide => 'Hide';

  @override
  String passphraseShort(int count) {
    return 'At least $count characters.';
  }

  @override
  String get passphraseDiffers => 'The two aren’t the same.';

  @override
  String get passphraseWorking =>
      'This takes a few seconds, on purpose: it slows down anyone who tries to guess.';

  @override
  String get passphraseWorkingLong =>
      'This can take a minute with many photos. Keep the app open.';

  @override
  String get passphraseEncrypt => 'Encrypt';

  @override
  String get passphraseOpen => 'Open';

  @override
  String get passphraseAskTitle => 'This file is encrypted';

  @override
  String get passphraseAskBody => 'Type the passphrase it was made with.';

  @override
  String get passphraseWrong =>
      'That doesn’t open it. If you are sure of the passphrase, the file is damaged.';

  @override
  String passphraseFailed(String error) {
    return 'That didn’t work: $error';
  }

  @override
  String get backupsDatedTitle => 'Daily copies';

  @override
  String get backupsDatedBody =>
      'In Downloads/PlateLog/auto: one per day for the last 7 days with a backup, plus one per week for 8 weeks.';

  @override
  String get backupsDatedEmpty =>
      'None yet. The first one is written after your next workout.';

  @override
  String get backupsMissing =>
      'This copy is no longer in Downloads/PlateLog/auto.';

  @override
  String get backupsTest => 'Test restore';

  @override
  String get backupsTestBody =>
      'Loads the newest copy into a separate database and checks it. Your data isn\'t touched.';

  @override
  String get backupsTestButton => 'Test';

  @override
  String backupsTestLast(String time) {
    return 'Last passed: $time';
  }

  @override
  String get backupsTestPassed => 'Test passed: this copy can be restored.';

  @override
  String get backupsTestFailed => 'Test restore failed';

  @override
  String get backupsUndo => 'Undo';

  @override
  String get backupsUndoRestore => 'Undo the last restore';

  @override
  String get backupsUndoClear => 'Undo “Clear All Data”';

  @override
  String get backupsUndoMerge => 'Undo the last exercise merge';

  @override
  String get backupsUndoCoachReset => 'Undo the coach reset';

  @override
  String backupsUndoBody(String time) {
    return 'Puts back your data as it was before $time. Available for 7 days.';
  }

  @override
  String get backupsUndoConfirm =>
      'Everything in the app now is replaced by the data from before.';

  @override
  String backupsUndoDropsWorkouts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count workouts logged since then go too.',
      one: 'The workout logged since then goes too.',
    );
    return '$_temp0';
  }

  @override
  String get backupsUndone => 'Your earlier data is back.';

  @override
  String get settingsExportData => 'Export Data';

  @override
  String get settingsExportDataBody => 'Export your workout data';

  @override
  String get settingsExport => 'Export';

  @override
  String get settingsRestore => 'Restore from backup';

  @override
  String get settingsRestoreBody =>
      'Replace all data with an \"Everything\" export, JSON, .zip or encrypted';

  @override
  String get settingsRestoreButton => 'Restore';

  @override
  String get settingsClearAll => 'Clear All Data';

  @override
  String get settingsClearAllBody => 'All workout data, with 7 days to undo';

  @override
  String get settingsDataInfoTitle => 'Data Storage Info';

  @override
  String get settingsDataInfoBody =>
      'Your workout data is stored locally on your device using SQLite. This means your data is private and doesn\'t require an internet connection. However, it\'s recommended to export your data regularly as a backup.';

  @override
  String settingsTimeToday(String clock) {
    return 'Today at $clock';
  }

  @override
  String get settingsBarWeight => 'Bar weight';

  @override
  String get settingsBarWeightHelp => 'An Olympic bar is 20 kg / 45 lbs';

  @override
  String get commonSave => 'Save';

  @override
  String get settingsExportDone => 'Export Completed';

  @override
  String settingsExportedTo(String what, String location) {
    return 'Exported $what to:\n$location';
  }

  @override
  String settingsExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get settingsChooseBackup => 'Choose a PlateLog backup';

  @override
  String settingsReadFailed(String error) {
    return 'Could not read the file: $error';
  }

  @override
  String settingsBackupFrom(String time) {
    return 'Backup from $time.';
  }

  @override
  String settingsBackupSummary(int workouts, int sets, int weights) {
    String _temp0 = intl.Intl.pluralLogic(
      workouts,
      locale: localeName,
      other: '$workouts workouts',
      one: '1 workout',
    );
    String _temp1 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets sets',
      one: '1 set',
    );
    String _temp2 = intl.Intl.pluralLogic(
      weights,
      locale: localeName,
      other: '$weights weight entries',
      one: '1 weight entry',
    );
    return '$_temp0 · $_temp1 · $_temp2';
  }

  @override
  String get settingsRestoreWarning =>
      'This replaces everything currently in the app, settings included. A copy of your current data is saved to Downloads/PlateLog first.';

  @override
  String settingsSafetyCopyFailed(String error) {
    return 'Could not save a copy of your current data, so nothing was restored: $error';
  }

  @override
  String settingsTrialFailed(String error) {
    return 'The backup didn\'t pass a test restore, so nothing was restored and your data is as it was. $error';
  }

  @override
  String settingsRestored(String path) {
    return 'Backup restored. Previous data saved to $path';
  }

  @override
  String settingsRestoreFailedBody(String error) {
    return 'The restore failed and your data was left as it was: $error';
  }

  @override
  String storageFull(int needed, int free) {
    return 'Not enough free space on the phone: $needed MB needed, $free MB free.';
  }

  @override
  String get settingsRestoreFailed => 'Restore failed';

  @override
  String get settingsClearAllConfirm =>
      'Delete all your workout data? A copy is kept first: Settings → Backups can undo this for 7 days.';

  @override
  String get settingsCleared => 'All data cleared successfully';

  @override
  String settingsClearFailed(String error) {
    return 'Failed to clear data: $error';
  }

  @override
  String settingsReminderAt(String days, String time) {
    return '$days at $time';
  }

  @override
  String get commonOff => 'Off';

  @override
  String get settingsTime => 'Time';

  @override
  String get settingsEveryDay => 'Every day';

  @override
  String settingsColourDefault(String hex) {
    return '$hex · default';
  }

  @override
  String get exercisesMuscleMap => 'Muscle map';

  @override
  String get exercisesSearchHint => 'Search exercises...';

  @override
  String get exercisesFilterAll => 'All';

  @override
  String get exercisesNoneFound => 'No exercises found';

  @override
  String get exercisesNoneFoundFiltered =>
      'Try adjusting your search or filters';

  @override
  String get exercisesNoneYet => 'Add your first exercise to get started';

  @override
  String get exercisesClearFilters => 'Clear Filters';

  @override
  String get exercisesUnfavorite => 'Remove from favorites';

  @override
  String get exercisesFavorite => 'Add to favorites';

  @override
  String get exercisesOptions => 'Exercise options';

  @override
  String get exercisesAdd => 'Add Exercise';

  @override
  String get exercisesDeleteTitle => 'Delete Exercise';

  @override
  String get exercisesDeleteBody =>
      'Are you sure you want to delete this exercise? This action cannot be undone.';

  @override
  String exercisesDeleteFailed(String error) {
    return 'Could not delete the exercise: $error';
  }

  @override
  String get progressExerciseLoadError =>
      'Could not load progress for this exercise.';

  @override
  String get progressWeightLoadError => 'Could not load body weight history.';

  @override
  String exercisesArchiveTitle(String name) {
    return 'Archive $name?';
  }

  @override
  String exercisesArchiveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count sets stay',
      one: 'Its set stays',
    );
    return '$_temp0 in your history, records and charts. It leaves the library, the exercise pickers and the Coach. You can bring it back from the Archived filter.';
  }

  @override
  String get exercisesArchive => 'Archive';

  @override
  String exercisesArchived(String name) {
    return '$name archived';
  }

  @override
  String get exercisesFilterArchived => 'Archived';

  @override
  String get exercisesUnarchive => 'Unarchive';

  @override
  String get exercisesNoneArchived =>
      'No archived exercises. Deleting an exercise that has sets archives it.';

  @override
  String get exercisesMergeInto => 'Merge into…';

  @override
  String exercisesMergeIntoTitle(String name) {
    return 'Merge $name into';
  }

  @override
  String exercisesMergeConfirmTitle(String source, String target) {
    return 'Merge $source into $target?';
  }

  @override
  String exercisesMergeMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count sets move over, and records are worked out again.',
      one: 'Its set moves over, and records are worked out again.',
      zero: 'It has no sets.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates are updated.',
      one: '1 template is updated.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeRatings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count coach ratings move too.',
      one: '1 coach rating moves too.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeLoadTypes(
    String source,
    String target,
    String sourceType,
    String targetType,
    String sourceField,
    String targetField,
  ) {
    return 'Careful: $source is “$sourceType” and $target is “$targetType”. The sets keep their numbers, so a logged $sourceField will count as $targetField.';
  }

  @override
  String exercisesMergeEnd(String name) {
    return '$name is then deleted. Settings → Backups can undo this for 7 days.';
  }

  @override
  String get exercisesMerge => 'Merge';

  @override
  String exercisesMerged(String source, String target) {
    return '$source merged into $target';
  }

  @override
  String exercisesMergeFailed(String error) {
    return 'Merge failed, nothing was changed: $error';
  }

  @override
  String get categoriesTitle => 'Exercise Categories';

  @override
  String categoriesExerciseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises',
      one: '1 exercise',
    );
    return '$_temp0';
  }

  @override
  String categoriesArchivedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archived',
      one: '1 archived',
    );
    return '$_temp0';
  }

  @override
  String get categoriesOptions => 'Category options';

  @override
  String get categoriesNew => 'New Category';

  @override
  String categoriesExists(String name) {
    return 'A category named \"$name\" already exists.';
  }

  @override
  String categoriesSaveError(String error) {
    return 'Could not save the category: $error';
  }

  @override
  String get categoriesDeleteTitle => 'Delete Category';

  @override
  String categoriesDeleteBody(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String categoriesDeleted(String name) {
    return 'Deleted \"$name\"';
  }

  @override
  String categoriesDeleteError(String error) {
    return 'Could not delete the category: $error';
  }

  @override
  String categoriesDeleteNamed(String name) {
    return 'Delete \"$name\"';
  }

  @override
  String categoriesMoveExercises(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exercises still use this category. Move them to:',
      one: '1 exercise still uses this category. Move it to:',
    );
    return '$_temp0';
  }

  @override
  String categoriesMoveArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'That includes $count archived exercises, so their history keeps a category.',
      one:
          'That includes 1 archived exercise, so its history keeps a category.',
    );
    return '$_temp0';
  }

  @override
  String get categoriesNone => 'No categories';

  @override
  String get categoriesNoneBody => 'Add one to start grouping your exercises.';

  @override
  String get categoriesColourTitle => 'Category colour';

  @override
  String get categoriesEdit => 'Edit Category';

  @override
  String get categoriesNameLabel => 'Name *';

  @override
  String get categoriesNameRequired => 'Enter a name';

  @override
  String get categoriesDescription => 'Description';

  @override
  String get categoriesDescriptionHint => 'e.g. Chest, Shoulders, Triceps';

  @override
  String get categoriesColour => 'Colour';

  @override
  String get exerciseFormUpdated => 'Exercise updated successfully';

  @override
  String get exerciseFormEdit => 'Edit Exercise';

  @override
  String get exerciseFormName => 'Exercise Name *';

  @override
  String get exerciseFormNameRequired => 'Please enter an exercise name';

  @override
  String exerciseFormNameExists(String name) {
    return '\"$name\" already exists';
  }

  @override
  String exerciseFormNameArchived(String name) {
    return '\"$name\" is archived: unarchive it from Exercises → Archived';
  }

  @override
  String exerciseArchivedTitle(String name) {
    return '“$name” is archived';
  }

  @override
  String get exerciseArchivedBody =>
      'It kept its name and its history. Unarchive it to use it again, with all its past sets.';

  @override
  String exerciseUnarchived(String name) {
    return '$name is back in the library';
  }

  @override
  String get exerciseFormCategory => 'Category *';

  @override
  String get exerciseFormCategoryRequired => 'Please select a category';

  @override
  String get exerciseFormNotes => 'Instructions/Notes';

  @override
  String get exerciseFormType => 'Exercise Type';

  @override
  String get exerciseFormWeightBased => 'Weight-based';

  @override
  String get exerciseFormWeightBasedBody => 'Track weight lifted';

  @override
  String get exerciseFormTimeBased => 'Time-based';

  @override
  String get exerciseFormTimeBasedBody => 'Track duration';

  @override
  String get exerciseFormRepsBased => 'Reps-based';

  @override
  String get exerciseFormRepsBasedBody => 'Track repetitions';

  @override
  String get exerciseFormPlates => 'Loaded with plates';

  @override
  String get exerciseFormPlatesBody => 'Show the plate calculator';

  @override
  String get exerciseFormBarWeight => 'Bar weight';

  @override
  String get exerciseFormBarWeightHelp => 'Leave empty to use the default bar';

  @override
  String get exerciseFormBarWeightInvalid =>
      'Enter a positive weight, or leave empty';

  @override
  String get exerciseFormSaveChanges => 'Save Changes';

  @override
  String get exerciseFormTypeRequired =>
      'Enable at least one of Weight-based, Time-based or Reps-based';

  @override
  String get exerciseFormAdded => 'Exercise added successfully';

  @override
  String commonErrorDetail(String error) {
    return 'Error: $error';
  }

  @override
  String get templatesNone => 'No Templates Yet';

  @override
  String get templatesNoneBody =>
      'Create a template to quickly start a routine workout';

  @override
  String get templatesNew => 'New Template';

  @override
  String get templatesStart => 'Start workout';

  @override
  String get templatesDelete => 'Delete template';

  @override
  String get templatesActiveWorkout =>
      'Finish or cancel your active workout before starting a template';

  @override
  String get templatesDeleteTitle => 'Delete Template';

  @override
  String templatesDeleteBody(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String get templateAddExercise => 'Add Exercise to Template';

  @override
  String get templateAddSuperset => 'Add Superset to Template';

  @override
  String get templateNameRequired => 'Please enter a template name';

  @override
  String get templateExerciseRequired => 'Add at least one exercise';

  @override
  String templateSaveError(String error) {
    return 'Could not save template: $error';
  }

  @override
  String get templateName => 'Template Name';

  @override
  String get templateCategory => 'Category (optional)';

  @override
  String get templateCategoryNone => 'None';

  @override
  String get templateNotes => 'Notes (optional)';

  @override
  String get templateNoExercises => 'No exercises added yet';

  @override
  String get templateUnknownExercise => 'Unknown Exercise';

  @override
  String get templateRemoveExercise => 'Remove from template';

  @override
  String get templatesEdit => 'Edit template';

  @override
  String get templatesDuplicate => 'Duplicate';

  @override
  String templatesCopyName(String name) {
    return '$name (copy)';
  }

  @override
  String templatesCopied(String name) {
    return 'Saved as \"$name\"';
  }

  @override
  String get templatesOptions => 'Template options';

  @override
  String get templatesRotation => 'Rotation';

  @override
  String get templatesRotationBody =>
      'The Coach tab suggests these in order, one after the other. Long-press and drag to reorder.';

  @override
  String get detailSaveAsTemplate => 'Save as template';

  @override
  String templateSavedAs(String name) {
    return 'Saved as template \"$name\"';
  }

  @override
  String get templateNothingToSave => 'This workout has no exercises to save';

  @override
  String get workoutCompleteSaveTemplate => 'Also save as a template';

  @override
  String templateSetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '1 set',
    );
    return '$_temp0';
  }

  @override
  String get templateSetCountNone => 'No set count';

  @override
  String get templateFewerSets => 'Fewer sets';

  @override
  String get templateMoreSets => 'More sets';

  @override
  String setsPlannedProgress(int done, int planned) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$planned sets',
      one: '1 set',
    );
    return '$done of $_temp0';
  }

  @override
  String coachSetsDoneTemplateWhy(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'That makes the $sets sets your template plans',
      one: 'That was the set your template plans',
    );
    return '$_temp0; one more is optional.';
  }

  @override
  String coachTemplateSets(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets working sets',
      one: '1 working set',
    );
    return 'Your template plans $_temp0 on this lift.';
  }

  @override
  String get pickerSelectExercise => 'Select Exercise';

  @override
  String get pickerSelectExercises => 'Select Exercises';

  @override
  String pickerAddedToSelection(String name) {
    return '\"$name\" added to selection.';
  }

  @override
  String pickerAlreadyAdded(String name) {
    return '\"$name\" is already added.';
  }

  @override
  String get pickerSearch => 'Search exercises';

  @override
  String pickerCreateNamed(String name) {
    return 'Create \"$name\"';
  }

  @override
  String get pickerCreateNew => 'Create new exercise';

  @override
  String get pickerNoneYet => 'No exercises available yet';

  @override
  String get pickerCreateFirst => 'Create first exercise';

  @override
  String get pickerNoMatch => 'No exercises match your search';

  @override
  String pickerAddCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count Exercises',
      one: 'Add 1 Exercise',
    );
    return '$_temp0';
  }

  @override
  String pickerSelectAtLeast(int count) {
    return 'Select at least $count';
  }

  @override
  String get rangeLast30 => 'Last 30 Days';

  @override
  String get rangeLast90 => 'Last 90 Days';

  @override
  String get rangeLast6Months => 'Last 6 Months';

  @override
  String get rangeLastYear => 'Last Year';

  @override
  String get rangeAll => 'All Time';

  @override
  String get rangeLast30Short => '30d';

  @override
  String get rangeLast90Short => '90d';

  @override
  String get rangeLast6MonthsShort => '6m';

  @override
  String get rangeLastYearShort => '1y';

  @override
  String get rangeAllShort => 'All';

  @override
  String get metricTopSet => 'Top set';

  @override
  String get metricE1rm => 'Est. 1RM';

  @override
  String get metricVolume => 'Volume';

  @override
  String get metricReps => 'Reps';

  @override
  String get metricTopSetBody => 'Heaviest weight lifted that session';

  @override
  String get metricE1rmBody => 'Epley estimate from the best set';

  @override
  String get metricVolumeBody => 'Weight x reps, warm-ups excluded';

  @override
  String get metricRepsBody => 'Total working reps that session';

  @override
  String get chartLine => 'Line';

  @override
  String get chartBars => 'Bars';

  @override
  String get bandStrength => 'Strength';

  @override
  String get bandHypertrophy => 'Hypertrophy';

  @override
  String get bandEndurance => 'Endurance';

  @override
  String get bandStrengthReps => '1–5 reps';

  @override
  String get bandHypertrophyReps => '6–12 reps';

  @override
  String get bandEnduranceReps => '13+ reps';

  @override
  String get measureWaist => 'Waist';

  @override
  String get measureChest => 'Chest';

  @override
  String get measureHips => 'Hips';

  @override
  String get measureNeck => 'Neck';

  @override
  String get measureLeftArm => 'Left arm';

  @override
  String get measureRightArm => 'Right arm';

  @override
  String get measureLeftThigh => 'Left thigh';

  @override
  String get measureRightThigh => 'Right thigh';

  @override
  String get measureCalves => 'Calves';

  @override
  String get measureBodyFat => 'Body fat';

  @override
  String get homeBlockWorkout => 'Start / resume workout';

  @override
  String get homeBlockWelcome => 'Welcome card';

  @override
  String get homeBlockQuickActions => 'Quick actions';

  @override
  String get homeBlockHeatmap => 'Consistency & achievements';

  @override
  String get homeBlockRecent => 'Recent workouts';

  @override
  String get homeBlockWeightGoal => 'Weight goal';

  @override
  String get progressTabAnalytics => 'Analytics';

  @override
  String get progressTabBodyWeight => 'Body Weight';

  @override
  String get progressTabHistory => 'History';

  @override
  String get progressTapToChoose => 'Tap to choose an exercise';

  @override
  String progressTrendDown(String weight) {
    return '$weight decreasing';
  }

  @override
  String progressTrendStable(String weight) {
    return '$weight stable';
  }

  @override
  String progressShowMore(int count) {
    return 'Show $count more';
  }

  @override
  String get progressTabExercise => 'Exercise';

  @override
  String get progressDateRange => 'Date range';

  @override
  String get progressRepMaxes => 'Rep maxes';

  @override
  String get progressRepMaxesBody =>
      'Heaviest weight for at least that many reps, all-time';

  @override
  String commonRepCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reps',
      one: '1 rep',
    );
    return '$_temp0';
  }

  @override
  String get progressNoExercises => 'No exercises yet';

  @override
  String get progressSelectTitle => 'Select an Exercise';

  @override
  String get progressSelectBody =>
      'Choose an exercise from the dropdown above to view your progress';

  @override
  String get progressNoData => 'No Progress Data';

  @override
  String get progressNoDataBody =>
      'Complete some workouts with this exercise to see your progress';

  @override
  String get progressMaxWeight => 'MAX WEIGHT';

  @override
  String progressAllTime(String weight) {
    return 'All-time: $weight';
  }

  @override
  String get progressTotalVolume => 'TOTAL VOLUME';

  @override
  String get progressRecentSessions => 'Recent Sessions';

  @override
  String get progressWorkoutGone => 'That workout is no longer available.';

  @override
  String progressNoMetricData(String metric) {
    return 'No $metric data for this exercise yet.';
  }

  @override
  String get progressNoWeight => 'No Weight Data';

  @override
  String get progressNoWeightBody =>
      'Start logging your weight to track your progress';

  @override
  String get progressWeightTrend => 'Weight Trend';

  @override
  String progressTrendUp(String weight) {
    return '$weight increasing';
  }

  @override
  String get progressWeightHistory => 'Weight History';

  @override
  String get progressRecentEntries => 'Recent Entries';

  @override
  String get progressGoalLine => 'Goal';

  @override
  String get progressMetric => 'Metric';

  @override
  String get achievementMilestone => 'Milestone · ';

  @override
  String heatmapWeekProgress(int done, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal workouts',
      one: '1 workout',
    );
    return '$done of $_temp0';
  }

  @override
  String get heatmapGoalReached => 'Goal reached — anything else is a bonus.';

  @override
  String heatmapResets(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return 'Resets Monday · $_temp0';
  }

  @override
  String get achievementNewBest => 'New best · ';

  @override
  String achievementWorkouts(int count) {
    return '$count workouts';
  }

  @override
  String get achievementWorkoutsDetail => 'logged since you started';

  @override
  String get relativeToday => 'today';

  @override
  String get relativeYesterday => 'yesterday';

  @override
  String relativeDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String relativeWeeksAgo(int weeks) {
    return '${weeks}w ago';
  }

  @override
  String get detailRepeat => 'Repeat workout';

  @override
  String get detailAlreadyActiveBody =>
      'You already have a workout in progress. Finish or cancel it before starting a repeat of this workout.';

  @override
  String get detailRepeatBody =>
      'Start a new workout with the same exercises as this workout?';

  @override
  String get detailTitle => 'Workout Details';

  @override
  String get detailOptions => 'Workout options';

  @override
  String get detailRename => 'Rename';

  @override
  String get detailChangeDate => 'Change date and time';

  @override
  String get detailChangeDuration => 'Change duration';

  @override
  String get detailDurationHours => 'Hours';

  @override
  String get detailDurationMinutes => 'Minutes';

  @override
  String get detailDurationHint => 'Between 1 minute and 24 hours.';

  @override
  String get detailDurationRangeError =>
      'Enter a duration between 1 minute and 24 hours.';

  @override
  String get detailDurationEndsInFuture =>
      'With that duration the workout would end in the future. Move the start time earlier first.';

  @override
  String detailDurationShorterThanSets(String span) {
    return 'Your logged sets span $span. You can still save this duration.';
  }

  @override
  String get detailSetDeleted => 'Set deleted';

  @override
  String get detailDeleteLastSetTitle => 'Delete this workout?';

  @override
  String get detailDeleteLastSetBody =>
      'This is the only set in this workout. Delete the workout instead?';

  @override
  String get detailEditNotes => 'Notes';

  @override
  String get detailDelete => 'Delete workout';

  @override
  String get detailDeleteTitle => 'Delete this workout?';

  @override
  String detailDeleteBody(int sets, int records) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'Its $sets sets are deleted too',
      one: 'Its set is deleted too',
      zero: 'It has no sets',
    );
    String _temp1 = intl.Intl.pluralLogic(
      records,
      locale: localeName,
      other:
          ', including $records records. Later sets may become records instead.',
      one: ', including 1 record. Later sets may become records instead.',
      zero: '.',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get detailDeleted => 'Workout deleted';

  @override
  String get detailDateInFuture => 'A workout can’t be in the future.';

  @override
  String get detailDateEndsInFuture =>
      'At that time the workout would end in the future. Pick an earlier start.';

  @override
  String get detailNothingToRepeat => 'No exercises to repeat';

  @override
  String get detailNoExercises => 'No exercises recorded';

  @override
  String get detailDate => 'Date';

  @override
  String get detailSets => 'Sets';

  @override
  String get detailNotes => 'Notes';

  @override
  String detailUnknownExercise(int id) {
    return 'Unknown Exercise (ID: $id)';
  }

  @override
  String detailSaveSetError(String error) {
    return 'Could not save the set: $error';
  }

  @override
  String dateTodayAt(String time) {
    return 'Today, $time';
  }

  @override
  String dateYesterdayAt(String time) {
    return 'Yesterday, $time';
  }

  @override
  String dateAt(String date, String time) {
    return '$date, $time';
  }

  @override
  String get detailAlreadyActive => 'Workout Already in Progress';

  @override
  String detailAlreadyActiveNamed(String name) {
    return 'You already have \"$name\" in progress. Finish or cancel it before starting a repeat of this workout.';
  }

  @override
  String get detailGoToActive => 'Go to Active Workout';

  @override
  String get detailRepeatTitle => 'Repeat Workout';

  @override
  String detailRepeatNamed(String name) {
    return 'Start a new workout with the same exercises as \"$name\"?';
  }

  @override
  String get detailRepeatNote =>
      'Sets are not copied — you start from an empty log.';

  @override
  String get commonDeletedExercise => '(deleted exercise)';

  @override
  String editSetTitle(int number) {
    return 'Edit set $number';
  }

  @override
  String get historyNone => 'No Workouts Yet';

  @override
  String get historyNoneBody => 'Complete your first workout to see it here';

  @override
  String get historySearchHint => 'Search workouts, exercises, notes';

  @override
  String get historyClearSearch => 'Clear search';

  @override
  String get historyFilterExercise => 'Exercise';

  @override
  String get historyFilterCategory => 'Category';

  @override
  String get historyFilterDates => 'Dates';

  @override
  String get historyFilterRecords => 'With records';

  @override
  String historyMonthHeader(String month, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
    );
    return '$month · $_temp0';
  }

  @override
  String get historyNoMatches => 'No workouts match';

  @override
  String get historyLogPast => 'Log a past workout';

  @override
  String get historyLogPastBusy =>
      'Finish or cancel the workout in progress first.';

  @override
  String historyVolumeTotal(String weight) {
    return '$weight total';
  }

  @override
  String get heatmapTitle => 'Training Consistency';

  @override
  String get heatmapLast12Months => 'Last 12 months';

  @override
  String get heatmapRecentAchievements => 'Recent achievements';

  @override
  String get heatmapNoAchievements =>
      'Beat a previous best and it will show up here.';

  @override
  String analyticsVsLastWeek(int percent) {
    return '$percent% vs last week';
  }

  @override
  String get analyticsTrendEmpty =>
      'Log a few workouts and a trend will appear here.';

  @override
  String get analyticsByMonth => 'By calendar month, over the selected range';

  @override
  String get analyticsConsistencyEmpty =>
      'Finish a full week of training to see your adherence here.';

  @override
  String analyticsWeeksMet(int met, int weeks, int percent) {
    return '$met of $weeks weeks · $percent%';
  }

  @override
  String get analyticsWeightedEmpty =>
      'Log some weighted sets and this fills in.';

  @override
  String get analyticsBalanceEmpty =>
      'Tag exercises with muscle groups to see this.';

  @override
  String analyticsUnderTrained(String groups) {
    return 'Under-trained: $groups';
  }

  @override
  String get analyticsFocusEmpty => 'Log some sets and this fills in.';

  @override
  String get analyticsVolumeSplitEmpty => 'No weighted sets in this range yet.';

  @override
  String get analyticsRecordsEmpty =>
      'Beat a previous best and it will be listed here.';

  @override
  String get analyticsLoadError => 'Could not load your analytics.';

  @override
  String get analyticsWeekVsLast => 'This week vs last';

  @override
  String get analyticsMondayToSunday => 'Monday to Sunday';

  @override
  String get analyticsWorkouts => 'Workouts';

  @override
  String get analyticsNoDataLastWeek => 'no data last week';

  @override
  String analyticsLastWeekValue(String value) {
    return 'last week: $value';
  }

  @override
  String get analyticsLastWeekWasDeload =>
      'Last week was a deload week, so it isn\'t a fair comparison.';

  @override
  String get analyticsThisWeekIsDeload =>
      'This is a deload week: less than last week is the plan.';

  @override
  String get analyticsDeloadLeftOut => 'Deload weeks aren\'t counted.';

  @override
  String get analyticsOnlyDeload =>
      'This range only has deload weeks, which aren\'t counted here.';

  @override
  String get analyticsTrend => 'Training trend';

  @override
  String get analyticsByWeek => 'By week, over the selected range';

  @override
  String get analyticsWeek => 'Week';

  @override
  String get analyticsMonth => 'Month';

  @override
  String analyticsWorkoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
    );
    return '$_temp0';
  }

  @override
  String get analyticsConsistency => 'Consistency vs. goal';

  @override
  String analyticsConsistencyBody(int goal) {
    return 'Completed workouts per week against a goal of $goal';
  }

  @override
  String get analyticsNoData => 'No data yet';

  @override
  String analyticsOfGoal(int done, int goal) {
    return '$done of $goal';
  }

  @override
  String analyticsStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks on target',
      one: '1 week on target',
    );
    return '$_temp0';
  }

  @override
  String get analyticsVolumeByGroup => 'Volume by muscle group';

  @override
  String get analyticsVolumeByGroupBody =>
      'A set counts toward every muscle it trains, so the segments add up to more than the session total.';

  @override
  String get analyticsBalance => 'Muscle group balance';

  @override
  String get analyticsBalanced =>
      'Looks balanced across your trained muscle groups.';

  @override
  String get analyticsBalanceBody =>
      'Sets per group against the average, over the selected range';

  @override
  String get analyticsFocus => 'Training focus';

  @override
  String get analyticsFocusBody => 'Sets by rep range, over the selected range';

  @override
  String get analyticsVolumeSplit => 'Where your volume goes';

  @override
  String get analyticsVolumeSplitBody =>
      'By exercise category, over the selected range';

  @override
  String get analyticsRecords => 'Personal records';

  @override
  String get analyticsShowLess => 'Show less';

  @override
  String measureLoadError(String error) {
    return 'Error loading measurements: $error';
  }

  @override
  String get measureLog => 'Log measurements';

  @override
  String get measureUnitsHint =>
      'Lengths follow your weight unit: cm with kg, inches with lbs.';

  @override
  String measureSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count measurements saved',
      one: 'Measurement saved',
    );
    return '$_temp0';
  }

  @override
  String measureSaveError(String error) {
    return 'Error saving measurements: $error';
  }

  @override
  String get measureNoChange => 'no change';

  @override
  String get measureNoEntries => 'No entries yet';

  @override
  String get measureFillIn => 'Fill in any you measured';

  @override
  String get measureNoEntriesBody =>
      'No entries yet. Use \"Log measurements\" to add one.';

  @override
  String get measureEntryOptions => 'Entry options';

  @override
  String measureEditTitle(String type) {
    return 'Edit $type';
  }

  @override
  String get measureInvalid => 'Please enter a valid value';

  @override
  String measureUpdateError(String error) {
    return 'Error updating entry: $error';
  }

  @override
  String get measureDeleteTitle => 'Delete entry';

  @override
  String measureDeleteBody(String type, String date) {
    return 'Delete the $type entry from $date?';
  }

  @override
  String measureDeleteError(String error) {
    return 'Error deleting entry: $error';
  }

  @override
  String get weightTabWeight => 'Weight';

  @override
  String get weightTabMeasurements => 'Measurements';

  @override
  String get weightDeleteBody =>
      'Are you sure you want to delete this weight entry?';

  @override
  String weightLoadError(String error) {
    return 'Error loading weight entries: $error';
  }

  @override
  String get weightTitle => 'Body Tracking';

  @override
  String get weightLogTitle => 'Log Your Weight';

  @override
  String get weightNone => 'No Weight Entries';

  @override
  String get weightNoneBody => 'Add your first weight entry above';

  @override
  String get weightRequired => 'Please enter a weight value';

  @override
  String get weightInvalid => 'Please enter a valid weight';

  @override
  String get weightAdded => 'Weight entry added successfully';

  @override
  String weightAddError(String error) {
    return 'Error adding weight entry: $error';
  }

  @override
  String get weightEditTitle => 'Edit Weight Entry';

  @override
  String get weightUpdated => 'Weight entry updated';

  @override
  String get weightDeleteTitle => 'Delete Weight Entry';

  @override
  String get weightDeleted => 'Weight entry deleted';

  @override
  String get goalNoneBody => 'Set a target to track progress towards it';

  @override
  String goalToLose(String weight) {
    return '$weight to lose';
  }

  @override
  String goalToGain(String weight) {
    return '$weight to gain';
  }

  @override
  String get goalNone => 'No weight goal';

  @override
  String get goalSet => 'Set a target';

  @override
  String get goalReached => 'Goal reached';

  @override
  String get goalLogWeight => 'Log a weight to see progress';

  @override
  String get targetLabel => 'Target';

  @override
  String get targetHelp => 'Progress is measured from your current weight';

  @override
  String warmupRoundedStep(String step) {
    return 'Rounded down to the nearest $step';
  }

  @override
  String warmupLogCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Log $count warm-up sets',
      one: 'Log 1 warm-up set',
    );
    return '$_temp0';
  }

  @override
  String get muscleMapNoneDrawable =>
      'None of this exercise\'s muscle groups can be shown on the diagram.';

  @override
  String get muscleMapChoose => 'Choose Exercise';

  @override
  String get muscleMapTitle => 'Muscle Map';

  @override
  String get muscleMapChange => 'Change';

  @override
  String get muscleMapEmpty => 'See what an exercise works';

  @override
  String get muscleMapEmptyBody =>
      'Pick an exercise to highlight it on the muscle map.';

  @override
  String get exerciseDeleted => 'This exercise was deleted';

  @override
  String get exerciseEditTooltip => 'Edit exercise';

  @override
  String get exerciseInstructions => 'Instructions';

  @override
  String get exerciseMuscleGroups => 'Muscle Groups';

  @override
  String get plateTitle => 'Plate Calculator';

  @override
  String get plateTarget => 'Target weight';

  @override
  String get plateBar => 'Bar';

  @override
  String get platePerSide => 'Per side';

  @override
  String get plateEnterTarget => 'Enter a target weight';

  @override
  String get plateNone => 'No plates needed';

  @override
  String plateBelowBar(String bar) {
    return 'Lighter than the empty bar ($bar)';
  }

  @override
  String plateClosest(String achieved, String missing) {
    return 'Closest achievable: $achieved ($missing short)';
  }

  @override
  String get plateUse => 'Use this weight';

  @override
  String get warmupTitle => 'Warm-up sets';

  @override
  String get warmupRoundedPlates => 'Rounded down to what your plates can load';

  @override
  String get warmupWorking => 'Working weight';

  @override
  String get warmupEmpty =>
      'Enter a working weight above the bar to see the ramp.';

  @override
  String get warmupLog => 'Log warm-ups';

  @override
  String get hexLabel => 'Hex colour';

  @override
  String get hexInvalid => 'Not a hex colour';

  @override
  String get hexUse => 'Use colour';

  @override
  String get diagramFront => 'Front';

  @override
  String get diagramBack => 'Back';

  @override
  String get customiseWorkoutTitle => 'Workout screen';

  @override
  String get customiseWorkoutTile =>
      'Step buttons, last time, notes and what else shows while you train';

  @override
  String get customiseWorkoutMenu => 'Customise this screen';

  @override
  String get customiseWorkoutBody =>
      'What you switch off is only hidden: nothing you logged is lost.';

  @override
  String get customiseWorkoutForm => 'Adding a set';

  @override
  String get customiseWorkoutScreen => 'On the screen';

  @override
  String get settingStepButtons => '− and + buttons';

  @override
  String get settingStepBoth => 'Weight and reps';

  @override
  String get settingStepWeight => 'Weight only';

  @override
  String get settingStepReps => 'Reps only';

  @override
  String get settingWeightStep => 'Weight step';

  @override
  String get settingAutomatic => 'Automatic';

  @override
  String get settingWeightStepAuto =>
      'The step you usually take on each exercise';

  @override
  String get settingRepsStep => 'Reps step';

  @override
  String get settingLastTime => 'Last time, above the fields';

  @override
  String get settingLastTimeSets => 'Every set';

  @override
  String get settingLastTimeLine => 'One line';

  @override
  String get settingCopyLast => '“Same as last” button';

  @override
  String get settingCopyWeight => 'Copies the weight';

  @override
  String get settingCopyBoth => 'Copies weight and reps';

  @override
  String get settingNoteChip => 'Behind a button';

  @override
  String get settingNoteOpen => 'Always open';

  @override
  String get settingWarmupButton => 'Warm-up button';

  @override
  String get settingPlateCalculator => 'Plate calculator button';

  @override
  String get settingPlateCalculatorBody => 'On exercises loaded with plates';

  @override
  String get settingOddSet => 'Ask about unusual sets';

  @override
  String get settingOddSetBody => 'When weight or reps are far over your best';

  @override
  String get settingCounts => 'Exercise and set count';

  @override
  String get settingMuscles => 'Muscles under the exercise’s name';

  @override
  String get settingRestButton => 'Floating Rest Timer button';

  @override
  String get settingSupersetButton => 'Superset button';

  @override
  String get settingElseInMenu => 'If off, it’s in the menu at the top';

  @override
  String get setContinues => 'Completes last set';

  @override
  String get setContinuesBefore => 'Completes the set before';

  @override
  String setPartOf(int number) {
    return 'Completes set $number';
  }

  @override
  String setPartOfReps(int number, int reps) {
    return 'Completes set $number · $reps reps in all';
  }

  @override
  String setsDeletePartBody(int number) {
    return 'Delete what completes set $number? The set itself stays.';
  }

  @override
  String get settingContinues => '“Completes last set” button';

  @override
  String get settingContinuesBody =>
      'To finish a failed set with less weight, or for drop sets';

  @override
  String get customiseRestTile =>
      'Preset times, what happens after a set, sound and vibration';

  @override
  String get customiseRestMenu => 'Customise the timer';

  @override
  String get customiseRestAfter => 'Starting';

  @override
  String get customiseRestTimer => 'In the timer';

  @override
  String get customiseRestEnd => 'Alerts';

  @override
  String get settingRestAfterSet => 'After a set';

  @override
  String get settingRestAsk => 'Offer a rest';

  @override
  String get settingRestStart => 'Start it by itself';

  @override
  String get settingRestStartBody =>
      'For the exercise’s own time, else the coach’s, else the last one used. Not after a warm-up or between the exercises of a superset';

  @override
  String get settingRestNothing => 'Do nothing';

  @override
  String get settingRestSuperset => 'Rest inside a superset';

  @override
  String get settingRestPresets => 'Preset times';

  @override
  String get settingRestPresetsBody =>
      'From three to eight. Tap one to take it out.';

  @override
  String settingRestPresetAdd(String time) {
    return 'Add $time';
  }

  @override
  String settingRestPresetRemove(String time) {
    return 'Take out $time';
  }

  @override
  String settingRestStepsValue(int less, int more) {
    return '$less and $more s';
  }

  @override
  String settingSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String get settingRestEnd => 'At the end of a rest';

  @override
  String get settingRestEndAuto =>
      'Vibrates, and sounds if “Notification sound” is on';

  @override
  String get settingRestEndBoth => 'Sound and vibration';

  @override
  String get settingRestEndSound => 'Sound only';

  @override
  String get settingRestEndVibration => 'Vibration only';

  @override
  String get settingRestEndSilent => 'Silent';

  @override
  String get settingRestEndSilentBody => 'You still see that it is over';

  @override
  String get settingRestOngoing => 'Countdown among the notifications';

  @override
  String get settingRestOngoingBody => 'While you use other apps';

  @override
  String get settingMessageTime => 'Message after a set';

  @override
  String get settingMessageShort => 'Short';

  @override
  String get settingMessageNormal => 'Normal';

  @override
  String get settingMessageLong => 'Long';

  @override
  String get notifChannelRestNoVibration => 'Rest timer (no vibration)';

  @override
  String get notifChannelRestQuiet => 'Rest timer (no sound or vibration)';

  @override
  String get customiseWorkoutCoach => 'Coach';

  @override
  String get customiseWorkoutCoachBody =>
      'The coach itself, your goal and the check-in are in Settings, under Workout.';

  @override
  String get settingCoachRow => 'Coach’s target';

  @override
  String get settingCoachRowAll => 'With details';

  @override
  String get settingCoachRowTarget => 'Target only';

  @override
  String get settingCoachRowOff => 'The Coach tab stays as it is';

  @override
  String get settingCoachPlates => 'Plates per side';

  @override
  String get settingCoachReason => 'Reason';

  @override
  String get settingCoachReasonBody => '“Why?” always has all of it';

  @override
  String get settingCoachWarmup => 'Warm-up sets button';

  @override
  String get settingCoachRest => 'Suggested rest';

  @override
  String get settingCoachRating => 'Ask how it felt';

  @override
  String get settingCoachRatingBody =>
      'If off, the coach learns from your sets alone';

  @override
  String get settingDeloadOffer => 'Offer a deload';

  @override
  String get settingDeloadOfferBody =>
      'When a lift stalls. The Coach tab shows the stall either way';

  @override
  String get customiseTitle => 'Customise Home';

  @override
  String get customiseBody =>
      'Drag to reorder. Anything switched off is hidden from the home screen but keeps its place here, so you can switch it back on without losing your order.';

  @override
  String get customiseAllOff =>
      'Every section is switched off, so the home screen is empty.';

  @override
  String get customiseHidden => 'Hidden';

  @override
  String get muscleMapNoGroups =>
      'No muscle groups recorded for this exercise yet — add some with Edit to see them highlighted.';

  @override
  String get muscleMapWorked => 'Muscles worked';

  @override
  String muscleMapNotShown(String groups) {
    return 'Not shown on the diagram: $groups';
  }

  @override
  String get muscleAbs => 'Abs';

  @override
  String get muscleBack => 'Back';

  @override
  String get muscleBiceps => 'Biceps';

  @override
  String get muscleCalves => 'Calves';

  @override
  String get muscleChest => 'Chest';

  @override
  String get muscleCore => 'Core';

  @override
  String get muscleForearms => 'Forearms';

  @override
  String get muscleFullBody => 'Full Body';

  @override
  String get muscleGlutes => 'Glutes';

  @override
  String get muscleHamstrings => 'Hamstrings';

  @override
  String get muscleObliques => 'Obliques';

  @override
  String get muscleQuadriceps => 'Quadriceps';

  @override
  String get muscleShoulders => 'Shoulders';

  @override
  String get muscleTriceps => 'Triceps';

  @override
  String get muscleFrontDelts => 'Front Delts';

  @override
  String get muscleSideDelts => 'Side Delts';

  @override
  String get muscleRearDelts => 'Rear Delts';

  @override
  String get muscleLats => 'Lats';

  @override
  String get muscleLowerBack => 'Lower Back';

  @override
  String get muscleTraps => 'Traps';

  @override
  String get muscleAdductors => 'Adductors';

  @override
  String get muscleNeck => 'Neck';

  @override
  String get muscleUntagged => 'Untagged';

  @override
  String get categoryPush => 'Push';

  @override
  String get categoryPull => 'Pull';

  @override
  String get categoryLegs => 'Legs';

  @override
  String get categoryArms => 'Arms';

  @override
  String get categoryCore => 'Core';

  @override
  String get categoryFullBody => 'Full Body';

  @override
  String get categoryNone => 'Uncategorised';

  @override
  String get widgetThisWeek => 'THIS WEEK';

  @override
  String widgetOfGoal(int goal) {
    return 'of $goal';
  }

  @override
  String widgetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String widgetLastWeeks(int weeks) {
    return 'LAST $weeks WEEKS';
  }

  @override
  String widgetSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String widgetWorkoutsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'workouts',
      one: 'workout',
    );
    return '$_temp0';
  }

  @override
  String get restPaused => 'paused';

  @override
  String get restRemaining => 'remaining';

  @override
  String get notifWorkoutBody => 'Your workout is on the schedule for today.';

  @override
  String get notifWeighInBody => 'Log your body weight while it is fresh.';

  @override
  String get notifRestDoneBody => 'Time for your next set.';

  @override
  String get notifRestPaused => 'Rest paused';

  @override
  String get notifChannelRest => 'Rest timer';

  @override
  String get notifChannelRestBody => 'Alerts you when a rest period ends.';

  @override
  String get notifChannelRestSilent => 'Rest timer (silent)';

  @override
  String get notifChannelOngoing => 'Rest timer controls';

  @override
  String get notifChannelOngoingBody =>
      'The live rest countdown and its buttons, while a rest is running.';

  @override
  String get notifChannelReminders => 'Reminders';

  @override
  String get notifChannelRemindersBody =>
      'Your workout, weigh-in, and habit reminders.';

  @override
  String get notifChannelRemindersSilent => 'Reminders (silent)';

  @override
  String get notifWorkoutTitle => 'Time to train';

  @override
  String get notifWeighInTitle => 'Morning weigh-in';

  @override
  String get notifRestDone => 'Rest complete';

  @override
  String get notifResting => 'Resting';

  @override
  String notifRestLeft(String time) {
    return '$time left';
  }

  @override
  String get notifPause => 'Pause';

  @override
  String get notifResume => 'Resume';

  @override
  String get pdfColSet => 'Set';

  @override
  String get pdfColNote => 'Note';

  @override
  String get pdfDocTitle => 'PlateLog — workout history';

  @override
  String get pdfTitle => 'Workout history';

  @override
  String pdfPage(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String get pdfNoWorkouts => 'No completed workouts yet.';

  @override
  String pdfGenerated(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
    );
    return 'Generated $date · $_temp0';
  }

  @override
  String get pdfTime => 'Time';

  @override
  String get pdfNoSets => 'No sets logged.';

  @override
  String get pdfColExercise => 'Exercise';

  @override
  String get pdfWarmup => 'warm-up';

  @override
  String get setsColumnReps => 'Reps';

  @override
  String get coachGoalSettingTitle => 'Training goal';

  @override
  String get coachGoalBalanced => 'Balanced';

  @override
  String get coachGoalStrength => 'Strength';

  @override
  String get coachGoalSize => 'Size';

  @override
  String get coachGoalMaintain => 'Maintain';

  @override
  String get coachGoalBalancedBody => 'Follows the rep ranges you already use.';

  @override
  String get coachGoalStrengthBody =>
      'Fewer reps, heavier weights, a deload week sooner.';

  @override
  String get coachGoalSizeBody =>
      'At least 10 reps a set before the weight goes up.';

  @override
  String get coachGoalMaintainBody =>
      'Keeps your weights; they go up only when every set reaches the top of the range.';

  @override
  String coachRepRangeGoal(int min, int max, String goal, int usual) {
    return 'Rep range $min–$max for your goal ($goal), your usual top is $usual';
  }

  @override
  String get coachBlockTitle => 'Training block';

  @override
  String get coachBlockIdleBody =>
      'Plan 4–6 weeks of training that end in a deload week.';

  @override
  String get coachBlockPlan => 'Plan a block';

  @override
  String get coachBlockSheetTitle => 'Plan a training block';

  @override
  String get coachBlockGoalLabel => 'Goal';

  @override
  String get coachBlockLengthLabel => 'Length';

  @override
  String coachBlockWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String coachBlockSummary(int last, int weeks, String date) {
    return 'Weeks 1–$last: normal training. Week $weeks: deload, from $date.';
  }

  @override
  String get coachBlockStyleLabel => 'Kind of weeks';

  @override
  String get coachBlockStyleSteady => 'Steady';

  @override
  String get coachBlockStyleLinear => 'Linear';

  @override
  String get coachBlockLinearBody =>
      'Fewer reps and more weight by the week. It is for strength: studies see a small gain over steady training there, and none in muscle size.';

  @override
  String coachBlockLinearLifts(String lifts) {
    return 'Your main lifts follow it: $lifts. The others go on as usual.';
  }

  @override
  String get coachBlockLinearNone =>
      'Linear weeks need a main lift done for 12 reps or fewer, with 3 sessions or more.';

  @override
  String get coachBlockLinearNew =>
      'New: its numbers come from studies and common practice, not from your own training yet.';

  @override
  String coachBlockWeekLine(int week, String what) {
    return 'Week $week: $what';
  }

  @override
  String get coachBlockWeekLight => 'more reps, lighter';

  @override
  String get coachBlockWeekUsual => 'your usual reps, close to your best';

  @override
  String get coachBlockWeekHeavy => 'fewer reps, heavier';

  @override
  String get coachBlockWeekPeak =>
      'the heaviest, for a rep more than your best';

  @override
  String coachBlockWeekDeload(String date) {
    return 'deload, from $date';
  }

  @override
  String coachBlockThisWeek(String what) {
    return 'This week: $what.';
  }

  @override
  String coachBlockNextWeek(String what) {
    return 'Next week: $what.';
  }

  @override
  String get coachBlockStart => 'Start block';

  @override
  String get coachBlockNameBalanced => 'Training block';

  @override
  String get coachBlockNameStrength => 'Strength block';

  @override
  String get coachBlockNameSize => 'Size block';

  @override
  String get coachBlockNameMaintain => 'Maintenance block';

  @override
  String coachBlockRunningTitle(String name, int week, int weeks) {
    return '$name · week $week of $weeks';
  }

  @override
  String coachBlockDeloadFrom(String date) {
    return 'Deload week from $date.';
  }

  @override
  String get coachBlockDeloadPill => 'Deload';

  @override
  String get coachBlockStripLabel => 'Weeks of the training block';

  @override
  String get coachBlockEnd => 'End block';

  @override
  String get coachBlockEndTitle => 'End the training block?';

  @override
  String get coachBlockEndBody =>
      'Its deload week comes off the plan. Your goal stays as it is.';

  @override
  String get coachBlockEndConfirm => 'End it';

  @override
  String get exerciseFormTargets => 'Your targets';

  @override
  String get exerciseFormTargetsBody =>
      'Optional. What you leave empty is up to the coach.';

  @override
  String get exerciseFormRest => 'Rest after a set';

  @override
  String get exerciseFormTargetNone => 'Not set';

  @override
  String get exerciseFormRepsFrom => 'Reps from';

  @override
  String get exerciseFormRepsTo => 'Reps to';

  @override
  String get exerciseFormRepsSideHelp => 'On each side';

  @override
  String exerciseFormRepsInvalid(int max) {
    return 'Fill in both, from 1 to $max, the lower one first';
  }

  @override
  String get exerciseFormTargetRpe => 'Effort to aim for (RPE)';

  @override
  String get exerciseFormRepsBothSides => 'Reps count both sides';

  @override
  String get exerciseFormRepsBothSidesBody =>
      'For one-arm or alternating lifts logged as the total: 16 means 8 a side';

  @override
  String get exerciseFormLoadType => 'What the weight means';

  @override
  String get loadTypeExternal => 'Load';

  @override
  String get loadTypeBodyweight => 'Bodyweight';

  @override
  String get loadTypeAssisted => 'Assisted';

  @override
  String get loadTypeExternalBody => 'The weight you lift, as logged';

  @override
  String get loadTypeBodyweightBody =>
      'Your body weight plus a belt or vest: log the added weight, 0 for none';

  @override
  String get loadTypeAssistedBody =>
      'A machine or band helps: log the assistance, more is easier';

  @override
  String get setAddedWeight => 'Added weight';

  @override
  String get setAssistance => 'Assistance';

  @override
  String get bodyweightHintTitle => 'Looks like a bodyweight lift';

  @override
  String bodyweightHintBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count working sets were logged under 1 kg.',
      one: 'Its working set was logged under 1 kg.',
    );
    return '$_temp0 Mark it as bodyweight so the coach and the charts read it right?';
  }

  @override
  String get bodyweightHintNotNow => 'Not now';

  @override
  String get bodyweightHintMark => 'Mark as bodyweight';

  @override
  String bodyweightHintDialogTitle(String name) {
    return 'Mark $name as bodyweight?';
  }

  @override
  String get bodyweightHintDialogBody =>
      'From now on the weight you log is what you add with a belt or vest, 0 for none. The sets logged under 1 kg can become 0 kg added (a copy of your data is kept first), or stay as they are.';

  @override
  String get bodyweightHintKeep => 'Keep weights';

  @override
  String get bodyweightHintRewrite => 'Set them to 0 kg';

  @override
  String bodyweightHintDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Marked as bodyweight, $count sets set to 0 kg',
      one: 'Marked as bodyweight, 1 set set to 0 kg',
      zero: 'Marked as bodyweight',
    );
    return '$_temp0';
  }

  @override
  String get coachLoadBody => 'BW';

  @override
  String coachLoadAdded(String weight) {
    return 'BW + $weight';
  }

  @override
  String coachLoadAssisted(String weight) {
    return 'BW − $weight';
  }

  @override
  String coachReasonBodyweightMoreReps(int reps, int target, int cap) {
    return '$reps reps on every set: aim for $target. Weight goes on once you reach $cap.';
  }

  @override
  String coachReasonBodyweightAddLoad(int reps, int cap) {
    return '$reps reps, at least $cap: time to add weight with a belt or a vest.';
  }

  @override
  String get coachReasonAssistanceDone =>
      'You no longer need assistance: switch this lift to Bodyweight in its settings.';

  @override
  String get coachUnsupportedBodyWeight =>
      'Log your body weight (Progress → Body Weight) and the coach can plan this lift.';

  @override
  String get progressMostAdded => 'MOST ADDED';

  @override
  String get progressLeastAssistance => 'LEAST ASSISTANCE';

  @override
  String get metricAddedBody => 'Most weight added that session (BW = none)';

  @override
  String get metricAssistanceBody =>
      'Least assistance used that session: lower is better';

  @override
  String get metricEffectiveBody =>
      'On body weight plus added load, or minus assistance';

  @override
  String get progressRepMaxesAddedBody =>
      'Most weight added for at least that many reps, all-time';

  @override
  String get progressRepMaxesAssistedBody =>
      'Least assistance for at least that many reps, all-time';

  @override
  String get analyticsBodyweightBySets =>
      'Bodyweight and assisted lifts count by sets here, not by weight.';

  @override
  String get backupErrorSealedNewer =>
      'This encrypted file was made by a newer version of PlateLog. Update the app first.';

  @override
  String get backupErrorSealedDamaged => 'The encrypted file is damaged.';

  @override
  String get backupErrorPhotos =>
      'This is an archive of body photos, not a backup.';

  @override
  String get backupFailureKeyMissing =>
      'Backups are encrypted, but the key isn’t on this phone. Set the passphrase again in Settings → Backups.';

  @override
  String get backupErrorNotJson => 'The file is not valid JSON.';

  @override
  String get backupErrorNotBackup =>
      'This is not a PlateLog backup (JSON \"Everything\" export).';

  @override
  String get backupErrorNoVersion => 'The backup has no schema version.';

  @override
  String backupErrorNewer(int found, int known) {
    return 'This backup was made by a newer version of the app (schema version $found; this one knows up to $known). Update the app, then restore.';
  }

  @override
  String get backupErrorNoTables => 'The backup has no tables.';

  @override
  String get backupErrorDamaged =>
      'The backup is damaged: some of its data is not in the expected shape.';

  @override
  String get backupErrorTruncated =>
      'The backup is cut short or damaged: it can\'t be read to the end. Try another copy.';

  @override
  String backupErrorMissing(String names) {
    return 'The backup is incomplete. Missing: $names.';
  }

  @override
  String backupErrorCounts(String details) {
    return 'The backup doesn\'t hold what was saved in it: $details.';
  }

  @override
  String backupErrorInvalidRows(String names) {
    return 'The backup is damaged. Missing or invalid values in: $names.';
  }

  @override
  String backupErrorDuplicates(String names) {
    return 'The backup is damaged. Repeated entries in: $names.';
  }

  @override
  String backupFailureNotWritten(String error) {
    return 'it couldn\'t be written: $error';
  }

  @override
  String get backupFailureMissing => 'the file isn\'t there after saving it.';

  @override
  String backupFailureUnreadable(String error) {
    return 'it can\'t be read back: $error';
  }

  @override
  String get backupFailureDamaged =>
      'the file doesn\'t hold what was saved: it is cut short or damaged.';

  @override
  String backupFailureNotRestorable(String error) {
    return 'the file is as saved, but some data in the app is not valid and it could not be restored: $error';
  }

  @override
  String backupTrialFailed(String error) {
    return 'The backup couldn\'t be loaded: $error';
  }

  @override
  String backupTrialIncomplete(String details) {
    return 'Not all of the backup could be loaded: $details.';
  }

  @override
  String backupTrialUnsound(String error) {
    return 'The backup loads, but the data in it is damaged: $error';
  }

  @override
  String backupCountItem(String name, int found, int expected) {
    return '$name ($found of $expected)';
  }

  @override
  String backupTableName(String table) {
    String _temp0 = intl.Intl.selectLogic(table, {
      'user_profiles': 'profile and settings',
      'exercise_categories': 'categories',
      'exercises': 'exercises',
      'workout_sessions': 'workouts',
      'exercise_sets': 'sets',
      'weight_entries': 'body weight',
      'workout_templates': 'templates',
      'workout_exercise_groups': 'supersets',
      'body_measurements': 'measurements',
      'coach_feedback': 'coach ratings',
      'readiness': 'check-ins',
      'daily_habits': 'habits',
      'foods': 'your foods',
      'food_entries': 'food eaten',
      'habit_definitions': 'habit settings',
      'habit_logs': 'habits by day',
      'meal_templates': 'saved meals',
      'meal_template_items': 'foods of saved meals',
      'other': 'other data',
    });
    return '$_temp0';
  }

  @override
  String get backupWarningChanged =>
      'This file was changed after PlateLog wrote it.';

  @override
  String backupWarningNoExercise(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count sets belong to exercises that aren\'t in the file. They are kept under “Deleted exercise”.',
      one: '1 set belongs to an exercise that isn\'t in the file. It is kept under “Deleted exercise”.',
    );
    return '$_temp0';
  }

  @override
  String backupWarningReferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count entries refer to data that isn\'t in the file and may not show.',
      one: '1 entry refers to data that isn\'t in the file and may not show.',
    );
    return '$_temp0';
  }

  @override
  String coachRepRangeGoalBothSides(
    int min,
    int max,
    String goal,
    int sideMin,
    int sideMax,
    int usual,
  ) {
    return 'Rep range $min–$max for your goal ($goal), $sideMin–$sideMax a side, your usual top is $usual';
  }

  @override
  String get regionChest => 'Chest';

  @override
  String get regionChestRole =>
      'Pushes the arms forward and draws them together.';

  @override
  String get regionChestCue =>
      'Keep your shoulder blades back and down: if the shoulders slide forward, they take over the work.';

  @override
  String get regionShoulders => 'Shoulders';

  @override
  String get regionShouldersRole =>
      'Raise the arm in every direction and steady the body’s most mobile joint.';

  @override
  String get regionShouldersCue =>
      'Raise the weights slightly in front of you, not straight out to the side.';

  @override
  String get regionRearDelts => 'Rear delts';

  @override
  String get regionRearDeltsRole =>
      'Pull the arm backwards and keep the shoulder open.';

  @override
  String get regionRearDeltsCue =>
      'Lead with the elbows, going wide, and leave the shoulder blades almost still.';

  @override
  String get regionTraps => 'Traps';

  @override
  String get regionTrapsRole =>
      'Move and steady the shoulder blades; hold up the neck and your posture.';

  @override
  String get regionTrapsCue =>
      'When you pull, think of squeezing the shoulder blades together, not of shrugging.';

  @override
  String get regionLats => 'Lats';

  @override
  String get regionLatsRole =>
      'Bring the arms from overhead down to the body: they give the back its width.';

  @override
  String get regionLatsCue =>
      'Pull with your elbows, as if your hands were only hooks.';

  @override
  String get regionLowerBack => 'Lower back';

  @override
  String get regionLowerBackRole =>
      'Keeps the spine straight when you bend or lift.';

  @override
  String get regionLowerBackCue =>
      'Deadlifts and squats already work it: a neutral back comes before more weight.';

  @override
  String get regionAbs => 'Abs';

  @override
  String get regionAbsRole =>
      'Link the chest to the pelvis and stop the back from arching.';

  @override
  String get regionAbsCue =>
      'Breathe all the way out at the end of the movement: you will feel it far more.';

  @override
  String get regionObliques => 'Obliques';

  @override
  String get regionObliquesRole =>
      'Turn the torso and stop it from bending sideways.';

  @override
  String get regionObliquesCue => 'Slow and controlled, with no swing.';

  @override
  String get regionBiceps => 'Biceps';

  @override
  String get regionBicepsRole => 'Bend the elbow and turn the palm up.';

  @override
  String get regionBicepsCue =>
      'Elbows still beside your body, two or three seconds on the way down.';

  @override
  String get regionTriceps => 'Triceps';

  @override
  String get regionTricepsRole =>
      'Straighten the elbow: they are the largest part of the arm.';

  @override
  String get regionTricepsCue =>
      'Go to full extension without snapping into it.';

  @override
  String get regionForearms => 'Forearms';

  @override
  String get regionForearmsRole =>
      'Move the wrist and fingers, and decide how strong your grip is.';

  @override
  String get regionForearmsCue =>
      'They grow with pulls and deadlifts if you don’t always use straps.';

  @override
  String get regionGlutes => 'Glutes';

  @override
  String get regionGlutesRole =>
      'Extend the hip: walking, climbing, jumping, standing up.';

  @override
  String get regionGlutesCue =>
      'Pause for a second at the top with your pelvis tucked, without arching your back.';

  @override
  String get regionQuads => 'Quads';

  @override
  String get regionQuadsRole =>
      'Straighten the knee and brake you on the way down.';

  @override
  String get regionQuadsCue =>
      'Go as low as your pelvis stays still; knees follow the toes.';

  @override
  String get regionHamstrings => 'Hamstrings';

  @override
  String get regionHamstringsRole => 'Bend the knee and extend the hip.';

  @override
  String get regionHamstringsCue =>
      'In Romanian deadlifts push your hips back; don’t just lower your torso.';

  @override
  String get regionAdductors => 'Inner thighs';

  @override
  String get regionAdductorsRole => 'Close the legs and steady the pelvis.';

  @override
  String get regionAdductorsCue =>
      'Deep squats and lunges already train them well.';

  @override
  String get regionCalves => 'Calves';

  @override
  String get regionCalvesRole => 'Push you off the ground at every step.';

  @override
  String get regionCalvesCue =>
      'Pause at the bottom, in the stretch, and come all the way up.';

  @override
  String get regionShins => 'Shins';

  @override
  String get regionShinsRole => 'Lift the foot and cushion every step.';

  @override
  String get regionShinsCue =>
      'Walk on your heels or raise your toes against a wall.';

  @override
  String get bodyTitle => 'Body';

  @override
  String get homeBlockBody => 'Body and habits';

  @override
  String get bodyTabToday => 'Today';

  @override
  String get bodyTabShape => 'Shape';

  @override
  String get bodyTabPhotos => 'Photos';

  @override
  String get bodyTabPlan => 'Plan';

  @override
  String get bodyTabProgress => 'Progress';

  @override
  String get bodyLight => 'Studio light';

  @override
  String get bodyLightAuto => 'Time of day';

  @override
  String get bodyLightDawn => 'Dawn';

  @override
  String get bodyLightDay => 'Day';

  @override
  String get bodyLightSunset => 'Sunset';

  @override
  String get bodyLightNight => 'Night';

  @override
  String get bodyFigureLabel =>
      'Your 3D figure. Drag to turn it, tap a muscle to learn about it.';

  @override
  String get bodyViewFront => 'Front';

  @override
  String get bodyViewSide => 'Side';

  @override
  String get bodyViewBack => 'Back';

  @override
  String get bodyPeriodToday => 'Today';

  @override
  String bodyPeriodDays(int days) {
    return '$days d';
  }

  @override
  String get bodyScoreOf => 'of 100';

  @override
  String bodyScoreLabel(int points) {
    return 'Today’s score: $points of 100';
  }

  @override
  String get bodyAllDone => 'All done';

  @override
  String get bodyRestDay => 'Rest day';

  @override
  String get bodyRestDayBody =>
      'This week’s workouts are done. Today only habits count.';

  @override
  String get bodyNoWorkout => 'No workout planned';

  @override
  String get bodyNoWorkoutBody =>
      'Build a week in the Plan tab, or start an empty workout.';

  @override
  String bodySetsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets to go',
      one: '1 set to go',
    );
    return '$_temp0';
  }

  @override
  String bodySetsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets done',
      one: '1 set done',
    );
    return '$_temp0';
  }

  @override
  String bodyActiveWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active weeks',
      one: '1 active week',
    );
    return '$_temp0';
  }

  @override
  String get bodyFeelTitle => 'How do you feel?';

  @override
  String get bodyFeelUnset => 'Not set';

  @override
  String get bodyFeel1 => 'Drained';

  @override
  String get bodyFeel2 => 'Tired';

  @override
  String get bodyFeel3 => 'Normal';

  @override
  String get bodyFeel4 => 'Good';

  @override
  String get bodyFeel5 => 'At my best';

  @override
  String get bodyFeelHint =>
      'If you’re tired, move it down: today’s plan gets lighter.';

  @override
  String get bodyFeelLight =>
      'One set fewer per exercise today. Showing up is what counts.';

  @override
  String get bodySetsTitle => 'Today’s sets';

  @override
  String get bodySetsNext => 'Next workout';

  @override
  String bodySetsOf(int done, int planned) {
    return '$done of $planned';
  }

  @override
  String get bodyHabitWater => 'Water';

  @override
  String get bodyHabitSleep => 'Sleep';

  @override
  String get bodyHabitSteps => 'Steps';

  @override
  String bodyHabitWaterUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'glasses',
      one: 'glass',
    );
    return '$_temp0';
  }

  @override
  String bodyHabitMore(String habit) {
    return 'More: $habit';
  }

  @override
  String bodyHabitLess(String habit) {
    return 'Less: $habit';
  }

  @override
  String bodyHabitProgress(String value, String target) {
    return '$value of $target';
  }

  @override
  String bodyMuscleSets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets in the last 7 days.',
      one: '1 set in the last 7 days.',
      zero: 'No sets in the last 7 days.',
    );
    return '$_temp0';
  }

  @override
  String get bodyMuscleSetsGood => 'A good weekly volume.';

  @override
  String get bodyMuscleFeel => 'To feel it work';

  @override
  String get bodyMuscleExercises => 'Your exercises for it';

  @override
  String get bodyMuscleNoExercises =>
      'No exercise in your library lists this muscle.';

  @override
  String get bodyMusclePriority => 'Make it a priority';

  @override
  String get bodyMusclePriorityOn => 'Remove from priorities';

  @override
  String get bodyMusclePriorityHint =>
      'Priority muscles get one more set in every exercise of the plan that trains them first.';

  @override
  String bodyNumberRange(String range) {
    return 'Between $range';
  }

  @override
  String get bodyHabitWaterHint => 'Glasses of about 250 ml.';

  @override
  String get bodyShapeTitle => 'Your figure';

  @override
  String get bodyShapeIntro =>
      'It takes your measurements: a tape around the model reads the same. What you haven’t measured is estimated and marked ≈. Tap a value to change it.';

  @override
  String get bodyNow => 'Now';

  @override
  String get bodyIn12Weeks => 'In 12 weeks';

  @override
  String bodyForecastNote(String goal) {
    return 'A careful simulation for “$goal”, not a promise.';
  }

  @override
  String get bodyBasics => 'Basics';

  @override
  String get bodySex => 'Figure';

  @override
  String get bodySexMale => 'Male';

  @override
  String get bodySexFemale => 'Female';

  @override
  String get bodyBirthYear => 'Year of birth';

  @override
  String get bodyBirthYearHint =>
      'For the calories in your plan. Only the year is kept.';

  @override
  String get bodyHeight => 'Height';

  @override
  String get bodyWeight => 'Weight';

  @override
  String get bodyWeightHint => 'Saved as today’s weigh-in.';

  @override
  String bodyAge(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String get bodyTape => 'Tape measurements';

  @override
  String get bodyTapeHint =>
      'Snug, not tight. New values are saved with today’s date.';

  @override
  String get bodyEstimated => 'estimate';

  @override
  String get bodyGirthArm => 'Arm';

  @override
  String get bodyGirthThigh => 'Thigh';

  @override
  String get bodyGirthCalf => 'Calf';

  @override
  String get bodyLeft => 'Left';

  @override
  String get bodyRight => 'Right';

  @override
  String get bodyLeftThigh => 'Left';

  @override
  String get bodyRightThigh => 'Right';

  @override
  String get bodyHowNeck =>
      'Just below the larynx, sloping slightly down at the front.';

  @override
  String get bodyHowChest =>
      'At nipple height, arms down, after breathing out.';

  @override
  String get bodyHowWaistMale => 'At the navel, belly relaxed.';

  @override
  String get bodyHowWaistFemale =>
      'At the narrowest point, above the navel. The body fat formula needs it there.';

  @override
  String get bodyHowHips =>
      'At the widest point of the buttocks, feet together.';

  @override
  String get bodyHowArm => 'Halfway between shoulder and elbow, arm relaxed.';

  @override
  String get bodyHowThigh => 'Just below the buttock, weight on both legs.';

  @override
  String get bodyHowCalf => 'At the widest point, standing.';

  @override
  String get bodyReadingTitle => 'What your body says';

  @override
  String get bodyFat => 'body fat';

  @override
  String get bodyFatLogged => 'body fat, logged';

  @override
  String get bodyFatTape => 'body fat, from the tape';

  @override
  String get bodyFatGuess => 'body fat, rough guess';

  @override
  String get bodyWaistToHeight => 'waist ÷ height';

  @override
  String get bodyChestToWaist => 'chest ÷ waist';

  @override
  String get bodyReadUnderweight =>
      'Your weight is under the reference range for your height. See a doctor before training hard: eating enough comes first.';

  @override
  String get bodyReadWaistOver =>
      'Your waist is over half your height. Weights two to four times a week, steps every day and regular sleep work well together.';

  @override
  String get bodyReadWaistFine =>
      'Your waist is under half your height, the reference used for health: you can focus on strength and muscle.';

  @override
  String get bodyReadMeasure =>
      'Measure neck, waist and hips to make the body fat estimate more reliable.';

  @override
  String bodyReadBehind(String muscles) {
    return 'Worked little this week: $muscles.';
  }

  @override
  String get bodyReadNote =>
      'Body fat uses the US Navy tape formula, or the RFM formula when only the waist is measured: both can be several points off. PlateLog guides training; it doesn’t diagnose.';

  @override
  String get bodyReadIncomplete =>
      'Add your height and weight for a reading of your numbers.';

  @override
  String bodyCardSets(int done, int planned) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$done of $planned sets',
      one: '$done of 1 set',
    );
    return '$_temp0';
  }

  @override
  String get bodyPlanTitle => 'Your plan';

  @override
  String get bodyPlanIntro => 'The figure shows what this week trains.';

  @override
  String get bodyGoalTitle => 'Goal';

  @override
  String get bodyGoalMuscle => 'More muscle';

  @override
  String get bodyGoalLeaner => 'Less fat';

  @override
  String get bodyGoalStrength => 'More strength';

  @override
  String get bodyGoalHealth => 'Feel well';

  @override
  String get bodyGoalLeanEnough =>
      'At your weight there’s no need to eat less: calories stay level and the plan aims at strength.';

  @override
  String get bodyDaysTitle => 'Days a week';

  @override
  String get bodyEquipmentTitle => 'Equipment';

  @override
  String get bodyEquipmentGym => 'Gym';

  @override
  String get bodyEquipmentDumbbells => 'Dumbbells';

  @override
  String get bodyEquipmentBands => 'Bands';

  @override
  String get bodyEquipmentNone => 'None';

  @override
  String get bodyPriorityTitle => 'Muscles to push';

  @override
  String get bodyWeekTitle => 'The week';

  @override
  String get bodyWeekProgress =>
      'When you hit the top of the range in every set, add weight. In a workout the coach does this for you.';

  @override
  String get bodyDayFullA => 'Full body A';

  @override
  String get bodyDayFullB => 'Full body B';

  @override
  String get bodyDayFullC => 'Full body C';

  @override
  String get bodyDayUpperA => 'Upper body A';

  @override
  String get bodyDayUpperB => 'Upper body B';

  @override
  String get bodyDayLowerA => 'Lower body A';

  @override
  String get bodyDayLowerB => 'Lower body B';

  @override
  String get bodyDayPush => 'Push day';

  @override
  String get bodyDayPull => 'Pull day';

  @override
  String get bodyDayLegs => 'Leg day';

  @override
  String bodyLiftReps(int sets, int min, int max) {
    return '$sets × $min–$max';
  }

  @override
  String bodyLiftToLimit(int sets) {
    return '$sets × near your limit';
  }

  @override
  String bodyLiftRest(String time) {
    return 'rest $time';
  }

  @override
  String get bodyLiftNew => 'new';

  @override
  String get bodySavePlan => 'Save as templates';

  @override
  String get bodySavePlanTitle => 'Save the week?';

  @override
  String bodySavePlanBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates',
      one: '1 template',
    );
    return '$_temp0 will be added to yours. Nothing is replaced.';
  }

  @override
  String bodySavePlanNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count exercises aren’t in your library and will be added: $names.',
      one: '1 exercise isn’t in your library and will be added: $names.',
    );
    return '$_temp0';
  }

  @override
  String bodySavePlanGoal(int days, int goal) {
    return 'Set my weekly goal to $days workouts (now $goal)';
  }

  @override
  String bodyPlanSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count templates saved',
      one: '1 template saved',
    );
    return '$_temp0';
  }

  @override
  String get bodyEatTitle => 'How much to eat';

  @override
  String get bodyEatTarget => 'kcal a day to start from';

  @override
  String get bodyEatProtein => 'protein a day';

  @override
  String get bodyEatUsed => 'kcal you use, estimated';

  @override
  String bodyEatNote(String grams) {
    return 'Estimates from the Mifflin-St Jeor formula and $grams g of protein per kg. With a medical condition, a pregnancy or a difficult relationship with food, leave the numbers alone and talk to a doctor or a dietitian.';
  }

  @override
  String get bodyEatIncomplete =>
      'Add your base figure, year of birth, height and weight in the Shape tab to see it.';

  @override
  String get bodyEatMinor => 'Calorie targets are for adults only.';

  @override
  String get macroTitle => 'Macros';

  @override
  String get macroProtein => 'Protein';

  @override
  String get macroCarbs => 'Carbs';

  @override
  String get macroFat => 'Fat';

  @override
  String get macroAdd => 'Add food';

  @override
  String macroTileProtein(String grams) {
    return 'Protein $grams g';
  }

  @override
  String macroTileValue(String kcal, String grams, String target) {
    return '$kcal kcal, $grams of $target g of protein';
  }

  @override
  String macroSum(String kcal, String grams) {
    return '$kcal kcal · $grams g protein';
  }

  @override
  String macroOf(String grams, String target) {
    return '$grams of $target g';
  }

  @override
  String macroLeft(String kcal) {
    return '$kcal kcal left';
  }

  @override
  String macroOver(String kcal) {
    return '$kcal kcal over';
  }

  @override
  String get macroEaten => 'What you ate';

  @override
  String get macroEmpty => 'Nothing logged for this day.';

  @override
  String macroWeekAverage(int days, String kcal, String grams) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Average of the $days days logged: $kcal kcal, $grams g of protein.',
      one: '1 day logged: $kcal kcal, $grams g of protein.',
    );
    return '$_temp0';
  }

  @override
  String get macroWeekEmpty => 'Nothing logged this week.';

  @override
  String get macroWeekBefore => 'Week before';

  @override
  String get macroWeekAfter => 'Week after';

  @override
  String macroDayValue(String day, String kcal) {
    return '$day: $kcal kcal';
  }

  @override
  String get macroTargets => 'Daily targets';

  @override
  String get macroTargetsHint => 'Carbs take what protein and fat leave.';

  @override
  String macroTargetsCarbs(String grams) {
    return 'Carbs: $grams g';
  }

  @override
  String get macroTargetsTooMuch => 'Protein and fat alone are more than this.';

  @override
  String get macroTargetsSuggested => 'Use the suggested ones';

  @override
  String get macroTargetsOwn => 'These targets are your own.';

  @override
  String get macroTargetsKcal => 'kcal a day, your target';

  @override
  String get macroTargetsMissing =>
      'For suggested targets, add your base figure, year of birth, height and weight in the Shape tab. Or set your own.';

  @override
  String get foodSearch => 'Search a food';

  @override
  String get foodLately => 'Eaten lately';

  @override
  String get foodOwn => 'Your foods';

  @override
  String get foodCommon => 'Common foods';

  @override
  String get foodNew => 'New food';

  @override
  String get foodNumbers => 'Only numbers';

  @override
  String get foodNumbersHint =>
      'For a meal you can’t weigh: what you know is enough.';

  @override
  String get foodNoMatch =>
      'No food with this name. Add it with “New food”: the numbers are on its label.';

  @override
  String foodAddThis(String food) {
    return 'Add $food';
  }

  @override
  String foodRemoved(String food) {
    return '$food: removed';
  }

  @override
  String foodGrams(String amount) {
    return '$amount g';
  }

  @override
  String foodPortions(num count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$amount portions',
      one: '$amount portion',
    );
    return '$_temp0';
  }

  @override
  String get foodPortionUnit => 'portions';

  @override
  String get foodAmount => 'Amount';

  @override
  String get foodLess => 'Less';

  @override
  String get foodMore => 'More';

  @override
  String foodPiece(String grams) {
    return 'One is about $grams g.';
  }

  @override
  String get foodNameField => 'Name';

  @override
  String get foodNameOptional => 'Name (optional)';

  @override
  String get foodNameMissing => 'Give it a name';

  @override
  String get foodPer100 => 'For 100 g or ml';

  @override
  String get foodPerPortion => 'For a portion';

  @override
  String foodKcalFromMacros(String kcal) {
    return '≈ $kcal from the macros';
  }

  @override
  String get foodTooMuch => 'Over 100 g in 100 g';

  @override
  String get foodEdit => 'Edit this food';

  @override
  String get foodSource =>
      'Values of common foods: USDA FoodData Central. Carbs are without fibre, as on European labels.';

  @override
  String get foodNames =>
      'chickenBreastRaw=Chicken breast, raw|chickenBreastCooked=Chicken breast, cooked|chickenThighRaw=Chicken thigh, skinless, raw|chickenThighCooked=Chicken thigh, skinless, cooked|chickenDrumstickRaw=Chicken drumstick, skinless, raw|chickenLiverRaw=Chicken liver, raw|turkeyBreastRaw=Turkey breast, raw|turkeyBreastCooked=Turkey breast, cooked|turkeySliced=Turkey breast, sliced|beefMince5Raw=Ground beef 5% fat, raw|beefMince10Raw=Ground beef 10% fat, raw|beefMince15Raw=Ground beef 15% fat, raw|beefMince10Cooked=Ground beef 10% fat, cooked|beefSteakRaw=Beef steak, lean, raw|beefSteakCooked=Beef steak, lean, cooked|beefFilletRaw=Beef fillet, raw|beefLiverRaw=Beef liver, raw|vealRaw=Veal, lean, raw|porkLoinRaw=Pork loin, lean, raw|porkLoinCooked=Pork loin, lean, cooked|porkFilletRaw=Pork fillet, raw|lambRaw=Lamb, lean, raw|horseRaw=Horse meat, raw|rabbitRaw=Rabbit, raw|sausageRaw=Pork sausage, raw|hotDog=Hot dog sausage|hamCooked=Cooked ham|driedBeef=Bresaola, dried beef|salami=Salami|mortadella=Mortadella|baconCooked=Bacon, cooked|salmonRaw=Salmon, raw|salmonCooked=Salmon, cooked|salmonSmoked=Smoked salmon|tunaWater=Tuna in water, drained|tunaOil=Tuna in oil, drained|tunaRaw=Tuna steak, raw|codRaw=Cod, raw|codCooked=Cod, cooked|seaBassRaw=Sea bass, raw|troutRaw=Trout, raw|swordfishRaw=Swordfish, raw|tilapiaRaw=Tilapia, raw|mackerelRaw=Mackerel, raw|sardinesOil=Sardines in oil, drained|anchoviesOil=Anchovies in oil, drained|prawnsRaw=Shrimp, prawns, raw|squidRaw=Squid, raw|octopusRaw=Octopus, raw|musselsRaw=Mussels, raw|fishFingers=Fish sticks, cooked|egg=Egg|eggWhite=Egg white|eggYolk=Egg yolk|milkWhole=Whole milk|milkSemi=Semi-skimmed milk|milkSkimmed=Skimmed milk|yogurtGreek0=Greek yogurt 0% fat|yogurtGreek5=Greek yogurt 5% fat|yogurtWhole=Whole milk yogurt|yogurtLow=Low-fat yogurt|yogurtFruit=Fruit yogurt, low-fat|kefir=Kefir|cottageCheese=Cottage cheese|ricotta=Ricotta|mozzarella=Mozzarella|parmesan=Parmesan|pecorino=Pecorino|feta=Feta|gouda=Gouda|cheddar=Cheddar|swissCheese=Swiss cheese|provolone=Provolone|fontina=Fontina|brie=Brie|blueCheese=Blue cheese|goatCheese=Goat cheese, soft|creamCheese=Cream cheese|cream=Whipping cream|butter=Butter|wheyProtein=Whey protein powder|soyProtein=Soy protein isolate|tofu=Tofu|tempeh=Tempeh|soyMilk=Soy drink, unsweetened|almondMilk=Almond drink, unsweetened|riceRaw=White rice, raw|riceCooked=White rice, cooked|riceBrownRaw=Brown rice, raw|riceBrownCooked=Brown rice, cooked|pastaRaw=Pasta, dry|pastaCooked=Pasta, cooked|pastaWholeRaw=Whole wheat pasta, dry|pastaWholeCooked=Whole wheat pasta, cooked|eggPastaRaw=Egg noodles, dry|riceNoodlesCooked=Rice noodles, cooked|couscousRaw=Couscous, dry|couscousCooked=Couscous, cooked|bulgurRaw=Bulgur, dry|quinoaRaw=Quinoa, raw|quinoaCooked=Quinoa, cooked|barleyRaw=Pearl barley, raw|speltRaw=Spelt, raw|cornmeal=Cornmeal, dry|oats=Oats|cornFlakes=Corn flakes|granola=Granola|flourWhite=White flour|flourWhole=Whole wheat flour|breadWhite=White bread|breadWhole=Whole wheat bread|breadRye=Rye bread|pita=Pita bread|focaccia=Focaccia|tortillaWheat=Wheat tortilla|rusks=Rusks|breadsticks=Breadsticks|crackers=Crackers|riceCakes=Rice cake|pizza=Pizza with cheese|potatoRaw=Potatoes, raw|potatoBoiled=Potatoes, boiled|potatoBaked=Potatoes, baked|fries=French fries, chips|sweetPotatoRaw=Sweet potato, raw|sweetPotatoCooked=Sweet potato, baked|lentilsRaw=Lentils, dry|lentilsCooked=Lentils, cooked|chickpeasRaw=Chickpeas, dry|chickpeasTin=Chickpeas, canned, drained|beansTin=Kidney beans, canned, drained|blackBeansCooked=Black beans, cooked|peasFrozen=Peas, frozen|broadBeans=Broad beans, fresh|edamame=Edamame|lupins=Lupin beans, cooked|hummus=Hummus|apple=Apple|banana=Banana|orange=Orange|tangerine=Tangerine, mandarin|pear=Pear|peach=Peach|kiwi=Kiwi|apricot=Apricot|plum=Plum|strawberries=Strawberries|blueberries=Blueberries|raspberries=Raspberries|cherries=Cherries|grapes=Grapes|pineapple=Pineapple|mango=Mango|melon=Melon|watermelon=Watermelon|persimmon=Persimmon|pomegranate=Pomegranate|avocado=Avocado|dates=Medjool date|raisins=Raisins|figsDried=Dried figs|apricotsDried=Dried apricots|orangeJuice=Orange juice|appleJuice=Apple juice|tomato=Tomatoes|tomatoPassata=Tomato passata|tomatoesTin=Canned tomatoes|courgette=Zucchini, courgette|carrot=Carrots|broccoli=Broccoli|cauliflower=Cauliflower|cabbage=Cabbage|sprouts=Brussels sprouts|kale=Kale|spinach=Spinach|chard=Swiss chard|lettuce=Lettuce|rocket=Rocket, arugula|radicchio=Radicchio|pepper=Peppers|aubergine=Eggplant, aubergine|cucumber=Cucumber|fennel=Fennel|celery=Celery|onion=Onion|mushrooms=Mushrooms|asparagus=Asparagus|greenBeans=Green beans|artichoke=Artichokes|pumpkin=Pumpkin|beetroot=Beets, cooked|sweetcorn=Sweet corn, canned|almonds=Almonds|walnuts=Walnuts|hazelnuts=Hazelnuts|cashews=Cashews|pistachios=Pistachios|peanuts=Peanuts, roasted|pineNuts=Pine nuts|peanutButter=Peanut butter|almondButter=Almond butter|chia=Chia seeds|flax=Flax seeds|sunflowerSeeds=Sunflower seeds|pumpkinSeeds=Pumpkin seeds|oliveOil=Olive oil|seedOil=Sunflower oil|coconutOil=Coconut oil|olives=Green olives|mayonnaise=Mayonnaise|ketchup=Ketchup|pesto=Basil pesto|soySauce=Soy sauce|honey=Honey|sugar=Sugar|jam=Jam|hazelnutSpread=Chocolate hazelnut spread|chocolateDark=Dark chocolate 70–85%|chocolateMilk=Milk chocolate|biscuits=Plain cookies, biscuits|croissant=Croissant|spongeCake=Sponge cake|iceCream=Vanilla ice cream|granolaBar=Cereal bar|crisps=Potato chips, crisps|popcorn=Popcorn, plain|cola=Cola|energyDrink=Energy drink|beer=Beer|wineRed=Red wine|wineWhite=White wine|espresso=Espresso, no sugar';

  @override
  String bodyProgressSince(String change, String date) {
    return '$change since $date';
  }

  @override
  String bodyProgressSteady(String date) {
    return 'Steady weight since $date';
  }

  @override
  String get bodyProgressTitle => 'Your progress';

  @override
  String get bodyWeightEmpty =>
      'Log your weight once a week and the curve appears here.';

  @override
  String get bodyFiveWeeks => 'Last five weeks';

  @override
  String get bodyFiveWeeksHint =>
      'Each square is a day: the brighter it is, the more sets you did.';

  @override
  String bodyDaySets(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sets',
      one: '1 set',
      zero: 'no sets',
    );
    return '$date: $_temp0';
  }

  @override
  String get bodySetsPerMuscle => 'Sets per muscle, last 7 days';

  @override
  String get bodySetsPerMuscleHint =>
      'A set counts for every muscle its exercise lists. Tap one to learn about it.';

  @override
  String get bodyMeasuresTitle => 'Logged measurements';

  @override
  String get bodyMeasuresDate => 'Date';

  @override
  String get bodyMeasuresEmpty => 'Nothing measured yet.';

  @override
  String get bodyPhotosTitle => 'From photos to figure';

  @override
  String get bodyPhotosIntro =>
      'Add one photo from the front and one from the side, put the points on the edges of your body, and PlateLog works out the girths.';

  @override
  String get bodyPhotosPrivate =>
      'Photos stay in this app on this phone. They are never uploaded, and no backup contains them. They leave the app only in an encrypted archive that you make yourself. Uninstalling PlateLog deletes them.';

  @override
  String get photoArchiveTitle => 'To another phone';

  @override
  String get photoArchiveBody =>
      'Put all your photos and their points in one encrypted file, and bring it in on the other phone. Nothing that is already there is changed.';

  @override
  String get photoArchiveMake => 'Make an archive';

  @override
  String get photoArchiveBring => 'Add from an archive';

  @override
  String get photoArchiveMakeBody =>
      'You need the passphrase to open the archive on the other phone. Nobody can recover it.\n\nThe file goes to Download/PlateLog. Delete it once your photos have arrived.';

  @override
  String photoArchiveMade(String location) {
    return 'Your photos are in an encrypted file:\n$location';
  }

  @override
  String photoArchiveIn(int added, int known) {
    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$added photos added',
      one: '1 photo added',
      zero: 'No new photos',
    );
    String _temp1 = intl.Intl.pluralLogic(
      known,
      locale: localeName,
      other: ', $known were here already.',
      one: ', 1 was here already.',
      zero: '.',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get photoArchiveNotOurs =>
      'This isn’t an archive of photos from PlateLog.';

  @override
  String get photoArchiveIsBackup =>
      'This is a backup, not photos. Restore it in Settings → Restore from backup.';

  @override
  String get photoArchiveDamaged =>
      'The archive is damaged. No photo was added.';

  @override
  String get photoArchiveNotWritten =>
      'The archive doesn’t read back as it was written. Your photos are all still here: try again.';

  @override
  String get bodyPhotosTips =>
      'Phone at navel height, 2.5 to 3 metres away, whole body in the picture, fitted clothes, arms slightly away from your sides.';

  @override
  String get bodyPhotosMinor =>
      'Body photos are for adults only. The figure and the workouts work from the measurements all the same.';

  @override
  String get bodyPhotoFront => 'Front';

  @override
  String get bodyPhotoSide => 'Side';

  @override
  String get bodyPhotoBack => 'Back';

  @override
  String get bodyPhotoForMeasures => 'for the girths';

  @override
  String get bodyPhotoForCompare => 'to compare';

  @override
  String get bodyPhotoCamera => 'Take a photo';

  @override
  String get bodyPhotoGallery => 'Choose from gallery';

  @override
  String get bodyPhotoFailed =>
      'This picture can’t be opened. Try a JPG or a PNG.';

  @override
  String get bodyPhotoSaving => 'Preparing the photo…';

  @override
  String get bodyPhotoEditFront =>
      'Drag each point onto the edge of your body. Head and feet give the scale; then shoulders, chest, waist and hips.';

  @override
  String get bodyPhotoEditSide =>
      'Drag each point onto the edge of your body. Head and feet give the scale; then chest, waist and hips.';

  @override
  String get bodyPhotoEditBack =>
      'Drag each point onto the edge of your body. Head and feet give the scale; then shoulders and hips.';

  @override
  String get bodyPhotoWidths => 'Width';

  @override
  String get bodyPhotoDepths => 'Depth';

  @override
  String get bodyPhotoNeedsHeight =>
      'Add your height in the Shape tab to turn the photo into measurements.';

  @override
  String bodyPhotoTilt(String shoulders, String hips) {
    return 'Shoulders $shoulders, hips $hips. A few degrees are common and depend on the pose too.';
  }

  @override
  String get bodyTiltLevel => 'level';

  @override
  String bodyTiltLeft(String degrees) {
    return '$degrees° higher on the left of the photo';
  }

  @override
  String bodyTiltRight(String degrees) {
    return '$degrees° higher on the right of the photo';
  }

  @override
  String get bodyPointHead => 'Top of the head';

  @override
  String get bodyPointFeet => 'Soles of the feet';

  @override
  String get bodyPointShoulders => 'Shoulders';

  @override
  String bodyPointLeft(String name) {
    return '$name, left edge';
  }

  @override
  String bodyPointRight(String name) {
    return '$name, right edge';
  }

  @override
  String get bodyPhotoDelete => 'Delete photo';

  @override
  String get bodyPhotoDeleteBody => 'This photo is deleted for good.';

  @override
  String get bodyPhotoDeleteAll => 'Delete all photos';

  @override
  String bodyPhotoDeleteAllBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos are',
      one: '1 photo is',
    );
    return '$_temp0 deleted for good. No backup contains them.';
  }

  @override
  String get bodyPhotoResult => 'Girths from your photos';

  @override
  String get bodyPhotoResultBoth => 'From the front and side photos.';

  @override
  String get bodyPhotoResultFront =>
      'Without a side photo the depth is assumed: add one for a better result.';

  @override
  String get bodyPhotoResultNote =>
      'Clothes, perspective and points out of place can move the result by 5 to 10 cm. Check it with a tape.';

  @override
  String get bodyPhotoImplausible =>
      'At least one of these can’t be right. Open the photo again and check that the points are on the edges of your body.';

  @override
  String get bodyPhotoUse => 'Use them for the figure';

  @override
  String get bodyPhotoUseNote => 'From photos';

  @override
  String get bodyPhotoMine => 'Your photos';

  @override
  String get bodyPhotoCompare => 'Before and after';

  @override
  String get bodyPhotoCompareHint =>
      'Drag across the picture. Both are lined up at the head and the feet.';

  @override
  String get bodyClearKeepsPhotos =>
      'Body photos are not touched: delete them from Body → Photos.';

  @override
  String get historyLoadError => 'Couldn\'t load your workouts.';

  @override
  String get homeWelcomeUnnamed => 'Welcome back!';

  @override
  String get bodyTrend => 'Trend';

  @override
  String get bodyWeighed => 'Weighed';

  @override
  String get bodyTrendHint =>
      'The line leaves out the daily ups and downs of water and food.';

  @override
  String bodyRate(String change, String percent) {
    return '$change a week ($percent%)';
  }

  @override
  String get bodyRateNeeds =>
      'For your weekly pace: four weigh-ins or more in the last three weeks, at least ten days apart from first to last.';

  @override
  String bodyPaceGood(String goal) {
    return 'A good pace for “$goal”.';
  }

  @override
  String bodyPaceZone(String goal, String low, String high) {
    return 'For “$goal”, between $low% and $high% a week works best.';
  }

  @override
  String get bodyPaceFast =>
      'Over 1% a week, muscle goes with the fat: eat a little more.';

  @override
  String get bodyFatWaist => 'body fat, from the waist';

  @override
  String get bodyWaistToHips => 'waist ÷ hips';

  @override
  String get bodyFatMass => 'fat';

  @override
  String get bodyLeanMass => 'fat-free';

  @override
  String get bodyLeanIndex => 'fat-free index (FFMI)';

  @override
  String get bodyReadWaistHigh =>
      'Your waist is over six tenths of your height, the range doctors call high. It is worth a check-up, and even a few centimetres less count.';

  @override
  String get bodyReadWaistSite =>
      'Doctors measure it halfway between ribs and hips, a few centimetres more than your narrowest point: there it may be over half.';

  @override
  String bodySides(String left, String right, String unit, String percent) {
    return 'L $left · R $right $unit ($percent%)';
  }

  @override
  String get bodySidesHint => 'Up to half a centimetre can be the tape itself.';

  @override
  String get bodyGirthsTitle => 'Girths over time';

  @override
  String get bodyGirthsEmpty =>
      'Measured on two different days, it becomes a curve here.';

  @override
  String get bodyArms => 'Arms';

  @override
  String get bodyThighs => 'Thighs';

  @override
  String get bodyLeanChoice => 'Fat-free mass';

  @override
  String get bodyRange12Weeks => '12 weeks';

  @override
  String get bodyRangeYear => '1 year';

  @override
  String get bodyRangeAll => 'All';

  @override
  String bodyChartSummary(
    String name,
    String first,
    String from,
    String last,
    String to,
  ) {
    return '$name: $first on $from, $last on $to';
  }

  @override
  String healthFindHabitLog(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count habit entries without their habit',
      one: '1 habit entry without its habit',
    );
    return '$_temp0';
  }

  @override
  String healthFindMealItem(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foods of saved meals that are gone',
      one: '1 food of a saved meal that is gone',
    );
    return '$_temp0';
  }

  @override
  String get habitsTitle => 'Habits';

  @override
  String get habitsManage => 'Manage habits';

  @override
  String get habitsYours => 'Your habits';

  @override
  String get habitsRemoved => 'Removed';

  @override
  String get habitsNoMore =>
      'Your habits are beside the figure. Go back a day to fill in what you forgot, or add another one.';

  @override
  String get habitsScoreNote =>
      'Every habit here counts the same in the day’s score, with protein.';

  @override
  String get habitAdd => 'Add a habit';

  @override
  String get habitNew => 'One of your own';

  @override
  String get habitSettings => 'Habit settings';

  @override
  String get habitRestore => 'Put it back';

  @override
  String get habitRemove => 'Take it off the list';

  @override
  String habitRemoved(String habit) {
    return '$habit: off the list. What you logged is kept.';
  }

  @override
  String habitDeleteTitle(String habit) {
    return 'Delete “$habit”?';
  }

  @override
  String get habitDeleteBody => 'Every day you logged of it is deleted too.';

  @override
  String get habitCreatine => 'Creatine';

  @override
  String get habitMobility => 'Mobility';

  @override
  String get habitOutdoors => 'Daylight';

  @override
  String get habitNoAlcohol => 'No alcohol';

  @override
  String get habitCaffeine => 'No late caffeine';

  @override
  String get habitWeighIn => 'Weigh-in';

  @override
  String get habitCreatineHint =>
      '3 to 5 g a day, at any time: what counts is every day. With kidney problems, ask a doctor first.';

  @override
  String get habitCaffeineHint => 'None in the eight hours before bed.';

  @override
  String get habitWeighInHint => 'Ticks itself when you log your weight.';

  @override
  String get habitSleepHint =>
      'Last night’s sleep goes on the day you woke up.';

  @override
  String get habitSleepFloor => 'Adults need at least 7 hours.';

  @override
  String get habitDone => 'Done';

  @override
  String get habitNotDone => 'Not yet';

  @override
  String get habitMarkDone => 'Mark as done';

  @override
  String habitToggle(String habit) {
    return '$habit: done or not';
  }

  @override
  String get habitDayBefore => 'Day before';

  @override
  String get habitDayAfter => 'Day after';

  @override
  String habitTargetOf(String amount) {
    return 'Target: $amount';
  }

  @override
  String habitThisWeek(int done, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$done of $goal days this week',
      one: '$done of 1 day this week',
    );
    return '$_temp0';
  }

  @override
  String habitLastDays(int done, int days, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$done of the last $days days ($percent%)',
      one: '$done of 1 day ($percent%)',
    );
    return '$_temp0';
  }

  @override
  String get habitNoStreak =>
      'A missed day doesn’t undo a habit: what counts is how often you come back to it.';

  @override
  String get habitTarget => 'A day';

  @override
  String get habitUnit => 'Unit';

  @override
  String get habitStep => 'A tap adds';

  @override
  String habitSuggested(String amount) {
    return 'Suggested: $amount';
  }

  @override
  String get habitDaysAWeek => 'Days a week';

  @override
  String get habitDaysHint =>
      'Leave yourself a free day: a goal with some slack is kept for longer.';

  @override
  String get habitCue => 'When (optional)';

  @override
  String get habitCueHint => 'After breakfast';

  @override
  String get habitPinned => 'Beside the figure';

  @override
  String get habitPinnedBody =>
      'Three fit. The others are in the card below it.';

  @override
  String get habitBesideFigure => 'beside the figure';

  @override
  String get habitKindCheck => 'Done or not';

  @override
  String get habitKindCount => 'An amount';

  @override
  String habitADay(String amount) {
    return '$amount a day';
  }

  @override
  String habitAWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days a week',
      one: '1 day a week',
    );
    return '$_temp0';
  }

  @override
  String get habitReminder => 'Evening check on habits';

  @override
  String get notifHabitsTitle => 'How did today go?';

  @override
  String get notifHabitsBody => 'A minute to fill in your habits.';

  @override
  String get waterGlasses => 'Glasses';

  @override
  String get waterLitres => 'Litres';

  @override
  String get waterGlassSize => 'Your glass';

  @override
  String get waterTraining => 'Half a litre more on training days';

  @override
  String get scoreShow => 'Show the day’s score';

  @override
  String get scoreShowBody => 'Points out of 100, here and on Home';

  @override
  String get scoreSets => 'Sets';

  @override
  String get scoreHabitsEach => 'All worth the same';

  @override
  String get scoreWeekDone => 'This week’s goal is reached: today is free';

  @override
  String bodyFeelTitleOn(String day) {
    return 'How did you feel? $day';
  }

  @override
  String get mealBreakfast => 'Breakfast';

  @override
  String get mealLunch => 'Lunch';

  @override
  String get mealDinner => 'Dinner';

  @override
  String get mealSnacks => 'Snacks';

  @override
  String get mealOther => 'Without a meal';

  @override
  String mealAddTo(String meal) {
    return 'Add to: $meal';
  }

  @override
  String get mealSave => 'Save as a meal';

  @override
  String mealSaveHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foods',
      one: '1 food',
    );
    return '$_temp0 to log again with one tap.';
  }

  @override
  String mealSaved(String meal) {
    return '$meal: saved. You find it when you add food.';
  }

  @override
  String get mealsSaved => 'Your meals';

  @override
  String mealFoods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foods',
      one: '1 food',
    );
    return '$_temp0';
  }

  @override
  String mealLogged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foods added',
      one: '1 food added',
    );
    return '$_temp0';
  }

  @override
  String get mealCopyMenu => 'Copy from the day before';

  @override
  String get mealCopyDay => 'Same as the day before';

  @override
  String mealCopySlot(String meal) {
    return '$meal of the day before';
  }

  @override
  String get macroFiber => 'Fibre';

  @override
  String macroProteinGrams(String grams) {
    return '$grams g protein';
  }

  @override
  String macroWeekProtein(int days, String grams) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Average of the $days days logged: $grams g of protein.',
      one: '1 day logged: $grams g of protein.',
    );
    return '$_temp0';
  }

  @override
  String get macroQuiet => 'Protein and fibre only';

  @override
  String get macroQuietBody => 'No calories anywhere';

  @override
  String get macroCycle => 'More carbs on training days';

  @override
  String get macroCycleBody => 'Fewer on the others: the week stays the same';

  @override
  String macroCycleTraining(String kcal) {
    return 'Training day. Without a workout it would be $kcal kcal.';
  }

  @override
  String macroCycleRest(String kcal) {
    return 'A day without a workout. With one it would be $kcal kcal.';
  }

  @override
  String get bodyEatFiber => 'fibre a day';

  @override
  String bodyEatNoteLean(String grams) {
    return 'Estimates from the Mifflin-St Jeor formula and $grams g of protein per kg of fat-free mass. With a medical condition, a pregnancy or a difficult relationship with food, leave the numbers alone and talk to a doctor or a dietitian.';
  }

  @override
  String get energyTitle => 'What you use, by your logs';

  @override
  String get energyADay => 'a day to keep your weight';

  @override
  String get energyCalibrating =>
      'The figure above comes from a formula. With four weeks of food and weigh-ins, PlateLog works out your own.';

  @override
  String get energyFoodDays => 'days of food';

  @override
  String get energyWeighIns => 'weigh-ins, two weeks apart or more';

  @override
  String energyWhy(int days, String kcal, String change) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Over the last four weeks you logged $days full days, $kcal kcal on average, while your weight moved by $change a week.',
    );
    return '$_temp0';
  }

  @override
  String energyUse(String kcal) {
    return 'Make $kcal kcal my target';
  }

  @override
  String energyUsed(String kcal) {
    return 'Your target is $kcal kcal';
  }

  @override
  String get energyNote =>
      'It is worked out every Monday, and nothing changes until you say so. Food you leave out is left out here too, so the target still fits the way you log.';

  @override
  String get energySwitch => 'Learn from my logs';

  @override
  String get energySwitchBody => 'What you use, from your food and your weight';

  @override
  String bodyForecastPace(String weight) {
    return 'At your present pace: $weight.';
  }

  @override
  String get readinessFromHabits =>
      'What you logged today is filled in: change it if it’s off.';

  @override
  String get habitNotLogged => 'not logged';

  @override
  String get bodyFiveWeeksHabits =>
      'The brighter a day is, the closer it came to your target.';

  @override
  String get habitTrends => 'Habits and recovery';

  @override
  String get habitTrendsHint =>
      'The last seven days, and each week before them. Dashed: your target.';

  @override
  String habitDaysOf7(int days) {
    return '$days of 7 days';
  }

  @override
  String get bodyRange5Weeks => '5 weeks';

  @override
  String get bodyRange6Months => '6 months';

  @override
  String sleepShortNights(int short, int nights) {
    String _temp0 = intl.Intl.pluralLogic(
      nights,
      locale: localeName,
      other: 'Under 7 hours in $short of the last $nights nights logged.',
    );
    return '$_temp0';
  }

  @override
  String sleepWearing(int nights) {
    return '$nights short nights in a row: big lifts like the squat feel it first. An early night does more than another set.';
  }

  @override
  String get patternsTitle => 'Patterns in your logs';

  @override
  String get patternsIntro =>
      'How much stronger or weaker each lift was than its time before, on average.';

  @override
  String get patternSleep => 'After a full night or a short one';

  @override
  String get patternSleepGood => '7 h or more';

  @override
  String get patternSleepPoor => 'under 6.5 h';

  @override
  String get patternProtein => 'After a day with enough protein or too little';

  @override
  String get patternProteinGood => '90% or more of the target';

  @override
  String get patternProteinPoor => 'under 75%';

  @override
  String get patternEnergy => 'On a day you felt well or tired';

  @override
  String get patternEnergyGood => 'good or better';

  @override
  String get patternEnergyPoor => 'tired or drained';

  @override
  String patternGroup(int count, String sets) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
    );
    return '$_temp0\n$sets sets each';
  }

  @override
  String get patternClear => 'A difference you can see in your logs so far.';

  @override
  String get patternUnclear => 'Too close to tell apart so far.';

  @override
  String get patternsNote =>
      'This describes the last six months of your logs. It can’t say what caused what.';

  @override
  String volumeSplit(int direct, int indirect) {
    String _temp0 = intl.Intl.pluralLogic(
      direct,
      locale: localeName,
      other: '$direct sets',
      one: '1 set',
    );
    String _temp1 = intl.Intl.pluralLogic(
      direct,
      locale: localeName,
      other: '$direct sets for it in the last 7 days.',
      one: '1 set for it in the last 7 days.',
    );
    String _temp2 = intl.Intl.pluralLogic(
      indirect,
      locale: localeName,
      other:
          '$_temp0 for it in the last 7 days, and $indirect where it helped, which count half.',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String volumeLittle(int sets) {
    return 'That is little: about $sets a week is a solid base.';
  }

  @override
  String volumeSome(int sets) {
    return 'It helps already; about $sets a week is a solid base.';
  }

  @override
  String volumePlenty(int sets) {
    return 'Over $sets there is little more to gain: resting well does more.';
  }

  @override
  String get volumeHalf => 'Help counts half';

  @override
  String get volumeWhole => 'Every set whole';

  @override
  String get volumeHalfHint =>
      'The first muscle an exercise lists gets the whole set, the others half. Tap one to learn about it.';

  @override
  String get exerciseFormMusclesOrder =>
      'The main one first: on the Body screen the others count half.';

  @override
  String get recoveryTitle => 'Recovery';

  @override
  String get recoveryLegend => 'Red: still recovering';

  @override
  String get recoveryDone => 'Ready to train.';

  @override
  String get recoveryUnderway => 'Still recovering.';

  @override
  String get recoveryTired => 'Just worked: give it time.';

  @override
  String recoverySince(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Last worked $hours hours ago.',
      one: 'Last worked an hour ago.',
      zero: 'Last worked less than an hour ago.',
    );
    return '$_temp0';
  }

  @override
  String get recoveryNote =>
      'A rough estimate from your sets and the hours since. How it feels counts more.';

  @override
  String get bodyPhotoBefore => 'Before';

  @override
  String get bodyPhotoAfter => 'After';

  @override
  String bodyPhotoDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String bodyPhotoWeeks(int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String bodyPhotoWaist(String change) {
    return 'waist $change';
  }

  @override
  String get bodyPhotoPrevious => 'The photo before';

  @override
  String get exportHabits => 'Habits (CSV)';

  @override
  String get exportHabitsBody => 'one row for each habit and day';

  @override
  String get exportFood => 'Food (CSV)';

  @override
  String get exportFoodBody => 'one row for each food you ate';

  @override
  String get pdfWithBody => 'Include body and habits';

  @override
  String get pdfWithBodyHint =>
      'Weight, girths, and your average day of sleep, steps, water and food.';

  @override
  String get pdfBodyTitle => 'Body and habits';

  @override
  String get pdfBodyEmpty => 'Nothing logged in this time.';

  @override
  String get pdfWeightTrend => 'Weight, trend';

  @override
  String get pdfEnergy => 'Energy eaten';

  @override
  String pdfADay(String amount) {
    return '$amount a day';
  }

  @override
  String habitIcon(int number) {
    return 'Drawing $number';
  }

  @override
  String get setsUndoSet => 'Undo set';

  @override
  String energyWhyUntil(String date, int days, String kcal, String change) {
    return 'In the four weeks up to $date you logged $days full days, $kcal kcal on average, while your weight moved by $change a week. Since then too little is logged to work it out again.';
  }

  @override
  String get energyOnMonday =>
      'That is enough: your own figure comes next Monday.';

  @override
  String energySpan(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days more days needed between the first and the last weigh-in.',
      one: '1 more day needed between the first and the last weigh-in.',
    );
    return '$_temp0';
  }

  @override
  String get backupsUndoConfirmButton => 'Undo';

  @override
  String get exactAlarmAskTitle => 'Rest alert on time?';

  @override
  String get exactAlarmAskBody =>
      'When PlateLog isn\'t on screen, Android can tell you a rest is over a few minutes late. To get the alert on time, allow “Alarms & reminders” on the next page.';

  @override
  String get exactAlarmAskOpen => 'Open settings';

  @override
  String get exerciseFormMuscleMain => 'Main';

  @override
  String exerciseFormMuscleMainSemantics(String muscle) {
    return '$muscle, main muscle';
  }

  @override
  String exerciseFormMuscleMakeMain(String muscle) {
    return 'Make $muscle the main muscle';
  }

  @override
  String exerciseFormMuscleRemove(String muscle) {
    return 'Remove $muscle';
  }

  @override
  String get exerciseFormMuscleTapToMakeMain =>
      'Tap another selected muscle to make it main.';

  @override
  String get exerciseFormMuscleOther => 'Other…';

  @override
  String get exerciseFormMuscleOtherTitle => 'Other muscle';

  @override
  String get exerciseFormMuscleOtherHint => 'e.g., Hip flexors';

  @override
  String get exerciseFormFigureLabel =>
      'Preview of the muscles worked. Drag to turn, tap a muscle to toggle it.';

  @override
  String get analyticsKeyLifts => 'Key lifts';

  @override
  String get analyticsKeyLiftsSubtitleAuto =>
      'Your main lifts · 21-day windows';

  @override
  String get analyticsKeyLiftsSubtitlePinned => 'Pinned lifts · 21-day windows';

  @override
  String get analyticsKeyLiftsEmpty =>
      'Log a few workouts and your main lifts will appear here.';

  @override
  String analyticsKeyLiftsPeriodMonths(int months) {
    return '$months months';
  }

  @override
  String analyticsKeyLiftsOpensOn(int months, String date) {
    return '$months months opens $date';
  }

  @override
  String analyticsKeyLiftsNoPeriodYet(String date) {
    return '3-month comparison opens $date.';
  }

  @override
  String get analyticsKeyLiftsNotEnoughThen => 'Not enough then';

  @override
  String get analyticsKeyLiftsNotEnoughNow => 'Not enough now';

  @override
  String get analyticsKeyLiftsNotEnoughBoth => 'Not enough data';

  @override
  String get analyticsKeyLiftsLoggingChanged => 'Logging changed';

  @override
  String get analyticsKeyLiftsJumped =>
      'A big jump: they only compare if you log it as you did before.';

  @override
  String analyticsKeyLiftsE1rmLabel(String value) {
    return 'e1RM $value';
  }

  @override
  String analyticsKeyLiftsBestLabel(String value) {
    return 'Best $value';
  }

  @override
  String analyticsKeyLiftsMostRepsLabel(String value) {
    return 'Most reps $value';
  }

  @override
  String analyticsKeyLiftsThenToNow(String thenValue, String nowValue) {
    return '$thenValue → $nowValue';
  }

  @override
  String analyticsKeyLiftsSetValue(String load, String reps) {
    return '$load × $reps';
  }

  @override
  String analyticsKeyLiftsRepsPerSide(int reps) {
    return '$reps/side';
  }

  @override
  String analyticsKeyLiftsRepsOnlyValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reps',
      one: '1 rep',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count reps',
      one: '+1 rep',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsDown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '−$count reps',
      one: '−1 rep',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsPerSideUp(int count) {
    return '+$count/side';
  }

  @override
  String analyticsKeyLiftsRepsPerSideDown(int count) {
    return '−$count/side';
  }

  @override
  String analyticsKeyLiftsWeightDeltaUp(String weight) {
    return '+$weight';
  }

  @override
  String analyticsKeyLiftsWeightDeltaDown(String weight) {
    return '−$weight';
  }

  @override
  String analyticsKeyLiftsE1rmDeltaUp(String weight, String percent) {
    return '+$weight (+$percent%)';
  }

  @override
  String analyticsKeyLiftsE1rmDeltaDown(String weight, String percent) {
    return '−$weight (−$percent%)';
  }

  @override
  String analyticsKeyLiftsLessAssist(String weight) {
    return '$weight less assist';
  }

  @override
  String analyticsKeyLiftsMoreAssist(String weight) {
    return '$weight more assist';
  }

  @override
  String get analyticsKeyLiftsSteady => 'No change';

  @override
  String get analyticsKeyLiftsChoose => 'Choose key lifts';

  @override
  String analyticsKeyLiftsChooseSubtitle(int max) {
    return 'Pin up to $max lifts, or leave empty to use your coach\'s main lifts.';
  }

  @override
  String analyticsKeyLiftsSelectedCount(int count, int max) {
    return '$count of $max';
  }

  @override
  String get analyticsKeyLiftsUseAuto => 'Use auto';

  @override
  String get setsSwapFor => 'Swap for…';

  @override
  String get setsSwapHasSets => 'Only before logging sets';

  @override
  String workoutSwapTitle(String exercise) {
    return 'Swap $exercise';
  }

  @override
  String workoutSwapped(String from, String to) {
    return 'Swapped $from for $to';
  }

  @override
  String get pickerSimilarFirst => 'Similar muscles first';

  @override
  String get workoutReorderExercises => 'Reorder exercises';

  @override
  String get workoutReorderCoachNote =>
      'In a workout, the coach follows the order sets are logged, so moving a lift changes nothing until then. A template’s order decides the targets on the next-workout card.';

  @override
  String get templateReorderHint =>
      'Drag to reorder. The template’s order sets the targets on the next-workout card.';

  @override
  String get mealEditTitle => 'Edit meal';

  @override
  String mealUpdated(String meal) {
    return '$meal: saved';
  }

  @override
  String get mealEditEmpty =>
      'A meal needs at least one food. Add one to save, or delete the meal from its sheet.';

  @override
  String get mealEditHistoryNote =>
      'Changes apply the next time you log this meal. Days already logged stay as they are.';

  @override
  String mealRemoveItem(String food) {
    return 'Remove $food';
  }

  @override
  String get mealMoveUp => 'Move up';

  @override
  String get mealMoveDown => 'Move down';

  @override
  String get energyOverTime => 'Over time';

  @override
  String get energyLineUsed => 'You use';

  @override
  String get energyLineEaten => 'You eat';

  @override
  String get energyOverTimeNote =>
      'A point is a Monday, worked out from the four weeks before it. A gap is a time with too little logged. The oldest points lean more on the formula.';

  @override
  String weightWaist(int weeks, String weight, String waist) {
    return 'In $weeks weeks: weight $weight, waist $waist';
  }

  @override
  String changeSteady(String change) {
    return 'steady ($change)';
  }

  @override
  String get weightWaistRecomp =>
      'A steady weight with a smaller waist usually means less fat and more muscle.';

  @override
  String get weightWaistGain =>
      'Gaining weight with a steady waist usually means that little of it is fat.';

  @override
  String get weightWaistLoss =>
      'Weight and waist going down together usually means that most of it is fat.';

  @override
  String proteinMeals(int count, int grams) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count meals',
      one: '1 meal',
    );
    return '$_temp0 with $grams g of protein or more';
  }

  @override
  String get proteinMealsPartial =>
      'Food logged without a meal isn’t counted here.';

  @override
  String get habitTrainingTitle => 'Training days and rest days';

  @override
  String habitTrainingSplit(String habit, String training, String rest) {
    return '$habit: $training on training days, $rest on rest days';
  }

  @override
  String get habitTrainingNote =>
      'Averages of the days you logged in the last 12 weeks. It doesn’t say what causes what.';

  @override
  String get balanceTitle => 'Opposite muscles, last 30 days';

  @override
  String get balanceBack => 'Back';

  @override
  String get balanceShoulders => 'Front and side shoulders';

  @override
  String balanceSemantics(
    String first,
    String firstSets,
    String second,
    String secondSets,
  ) {
    return '$first $firstSets, $second $secondSets';
  }

  @override
  String balanceLess(String muscle) {
    return '$muscle: less than half the sets of the other';
  }

  @override
  String get balanceShow => 'Show on the figure';

  @override
  String get balanceNote =>
      'A muscle an exercise only helps with gets half a set. There is no proven right ratio. Tap a pair to see the one with fewer sets.';

  @override
  String get bodyPhotoGhostCorner => 'The photo before: in the corner';

  @override
  String get bodyPhotoGhostOver => 'The photo before: over this one';

  @override
  String get bodyPhotoGhostOff => 'The photo before: hidden';

  @override
  String get recordsTitle => 'Records';

  @override
  String get recordsAll => 'All records';

  @override
  String get recordsEmpty =>
      'Your personal records and round totals will be listed here, month by month.';

  @override
  String get recordsNote =>
      'A total belongs to the workout that crossed it. If you add or delete a past workout, it is worked out again.';

  @override
  String get recordsLoadError => 'Could not load your records';

  @override
  String milestoneSets(String count) {
    return '$count working sets';
  }

  @override
  String milestoneVolume(String weight) {
    return '$weight moved';
  }

  @override
  String get analyticsAllTime => 'All time';

  @override
  String get analyticsWeeksCovered =>
      'By week, the latest 12 at most in the selected range.';

  @override
  String get contentWorkouts => 'workouts';

  @override
  String get contentFood => 'food entries';

  @override
  String get contentHabitDays => 'days with habits';

  @override
  String get contentWeighIns => 'weigh-ins';

  @override
  String get contentMeasurements => 'measurements';

  @override
  String get healthCleanButton => 'Clean up';

  @override
  String get healthCleanTitle => 'Clean up the leftovers?';

  @override
  String get healthCleanGoes => 'What goes:';

  @override
  String healthCleanTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'the missing exercises of $count templates',
      one: 'the missing exercise of 1 template',
    );
    return '$_temp0';
  }

  @override
  String healthCleanSets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count sets without their exercise get an archived one, so you can see them again.',
      one: '1 set without its exercise gets an archived one, so you can see it again.',
    );
    return '$_temp0';
  }

  @override
  String get healthCleanSafe =>
      'No workout, set or weigh-in is deleted. You can undo this for 7 days in Settings → Backups.';

  @override
  String get healthCleanDone => 'Cleaned up. Undo is in Settings → Backups.';

  @override
  String healthCleanFailed(String error) {
    return 'The clean-up failed, and nothing was changed: $error';
  }

  @override
  String healthWhereFuture(String dates) {
    return 'Workouts of $dates. Open them in Progress → History and correct the date.';
  }

  @override
  String healthWhereDuplicate(String dates) {
    return 'Workouts of $dates. Nothing is lost; if a set is there twice, delete one in Progress → History.';
  }

  @override
  String get healthWhereActive =>
      'Finish or cancel the one that is open, then start the app again for the next.';

  @override
  String get healthWhereNoWorkout =>
      'They stay as they are. A backup from before may still have their workout.';

  @override
  String get healthWhereIntegrity => 'Restore a copy from Settings → Backups.';

  @override
  String get backupsUndoRepair => 'Undo the clean-up';

  @override
  String get backupsGone =>
      'The file is gone, or the app can’t read it any more';

  @override
  String get backupsForget => 'Remove from the list';

  @override
  String get exportSealed => 'Everything (encrypted)';

  @override
  String get exportSealedBody => 'every table, locked with your passphrase';

  @override
  String get exportZip => 'Everything (.zip)';

  @override
  String get exportZipBody =>
      'the full backup and every spreadsheet, in one file you can also restore from';

  @override
  String get exportShare => 'Share';

  @override
  String get exportShareFailed =>
      'Could not share the file. It is still in Downloads.';

  @override
  String get pdfPeriodTitle => 'Which workouts';

  @override
  String pdfPeriodDays(int days) {
    return 'Last $days days';
  }

  @override
  String get pdfPeriodYear => 'Last year';

  @override
  String get pdfPeriodAll => 'Everything';

  @override
  String pdfPeriodCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workouts',
      one: '1 workout',
      zero: 'no workouts',
    );
    return '$_temp0';
  }

  @override
  String pdfCovers(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get pdfNoneInPeriod => 'No completed workouts in this period.';

  @override
  String pdfHabitDays(int done, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$done of $_temp0';
  }
}
