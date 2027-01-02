import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// Title of the progressive-overload coach card and suggestion row.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get coachTitle;

  /// Status chip: fewer than three sessions logged.
  ///
  /// In en, this message translates to:
  /// **'Baseline'**
  String get coachStatusBaseline;

  /// Status chip: a new best in the last few sessions.
  ///
  /// In en, this message translates to:
  /// **'Progressing'**
  String get coachStatusProgressing;

  /// Status chip: no recent best, but not stalled.
  ///
  /// In en, this message translates to:
  /// **'Holding'**
  String get coachStatusHolding;

  /// Status chip: no progress for weeks; a deload is suggested.
  ///
  /// In en, this message translates to:
  /// **'Stalled'**
  String get coachStatusStalled;

  /// Status chip: in the middle of a deload.
  ///
  /// In en, this message translates to:
  /// **'Deload'**
  String get coachStatusDeloading;

  /// Label above the estimated one-rep max.
  ///
  /// In en, this message translates to:
  /// **'Estimated 1RM'**
  String get coachEstimatedOneRepMax;

  /// Label above the best set of the last session (shown instead of a 1RM for high-rep exercises).
  ///
  /// In en, this message translates to:
  /// **'Last top set'**
  String get coachLastTopSet;

  /// Trend change, positive; span is coachSpanDays or coachSpanWeeks.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% in {span}'**
  String coachChangeUp(String percent, String span);

  /// Trend change, negative; span as in coachChangeUp.
  ///
  /// In en, this message translates to:
  /// **'−{percent}% in {span}'**
  String coachChangeDown(String percent, String span);

  /// Trend change under 1%; span as in coachChangeUp.
  ///
  /// In en, this message translates to:
  /// **'Flat over {span}'**
  String coachChangeFlat(String span);

  /// How long the trend change covers, under three weeks
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String coachSpanDays(int count);

  /// How long the trend change covers, from three weeks up
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String coachSpanWeeks(int count);

  /// Workout coach row, plate-loaded lifts: the plates on each side, e.g. 25 + 10 + 1.25
  ///
  /// In en, this message translates to:
  /// **'{plates} per side'**
  String coachPlatesPerSide(String plates);

  /// Workout coach row: the target is the bar without plates
  ///
  /// In en, this message translates to:
  /// **'Empty bar'**
  String get coachPlatesEmptyBar;

  /// Workout coach row, before the first set: opens the warm-up sheet for the target weight
  ///
  /// In en, this message translates to:
  /// **'Warm-up sets'**
  String get coachWarmupChip;

  /// Heading of the suggestion block.
  ///
  /// In en, this message translates to:
  /// **'Next session'**
  String get coachNextSession;

  /// A weight and a rep count, e.g. '92.5 kg × 8'.
  ///
  /// In en, this message translates to:
  /// **'{weight} × {reps}'**
  String coachWeightTimesReps(String weight, String reps);

  /// A rep range, e.g. '6–8'.
  ///
  /// In en, this message translates to:
  /// **'{min}–{max}'**
  String coachRepsRange(int min, int max);

  /// Target for the second set at the same weight.
  ///
  /// In en, this message translates to:
  /// **'Set 2: aim for {reps}+'**
  String coachSecondSet(int reps);

  /// Footer of the suggestion block.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max}, learned from your sessions'**
  String coachRepRangeLearned(int min, int max);

  /// Coach card: in place of the rep range while a linear block runs.
  ///
  /// In en, this message translates to:
  /// **'This week’s reps come from your linear block'**
  String get coachRepRangeBlock;

  /// Coach card: the rep range the lifter chose for this exercise.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max}, set by you'**
  String coachRepRangeOwn(int min, int max);

  /// The same when the reps count both sides.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max}, set by you: {sideMin}–{sideMax} a side'**
  String coachRepRangeOwnBothSides(int min, int max, int sideMin, int sideMax);

  /// A target with the effort the lifter aims for, e.g. 100 kg × 6–8 at RPE 8.
  ///
  /// In en, this message translates to:
  /// **'{target} at RPE {rpe}'**
  String coachTargetAtRpe(String target, String rpe);

  /// Footer while the rep range is still the default.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max} until you have 3 sessions'**
  String coachRepRangeDefault(int min, int max);

  /// Why-sheet line about the weight increment on machines and dumbbells.
  ///
  /// In en, this message translates to:
  /// **'Weight step {step}, from the weights you use'**
  String coachWeightStepLearned(String step);

  /// Why-sheet line about the weight increment on plate-loaded lifts.
  ///
  /// In en, this message translates to:
  /// **'Weight step {step}, the smallest plate pair'**
  String coachWeightStepPlates(String step);

  /// Button that opens the explanation sheet.
  ///
  /// In en, this message translates to:
  /// **'Why?'**
  String get coachWhy;

  /// Title of the explanation sheet.
  ///
  /// In en, this message translates to:
  /// **'Why this suggestion'**
  String get coachWhyTitle;

  /// Caption of the chart in the explanation sheet.
  ///
  /// In en, this message translates to:
  /// **'Estimated 1RM, last {count} sessions'**
  String coachTrendOneRepMax(int count);

  /// Caption of the chart for high-rep exercises.
  ///
  /// In en, this message translates to:
  /// **'Strength trend, last {count} sessions'**
  String coachTrendIndex(int count);

  /// Legend for the moving-average line.
  ///
  /// In en, this message translates to:
  /// **'The line is the average of your last 3 sessions.'**
  String get coachTrendAverage;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get coachEmptyTitle;

  /// Empty state body.
  ///
  /// In en, this message translates to:
  /// **'Log this exercise in a workout and the coach will suggest your next weight and reps.'**
  String get coachEmptyBody;

  /// Title while fewer than three sessions are logged.
  ///
  /// In en, this message translates to:
  /// **'Building your baseline'**
  String get coachBaselineTitle;

  /// Body while fewer than three sessions are logged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 of {target} sessions logged.} other{{count} of {target} sessions logged.}} Trends and stall checks start after {target}.'**
  String coachBaselineBody(int count, int target);

  /// Shown for exercises the coach can't steer.
  ///
  /// In en, this message translates to:
  /// **'The coach works with weight × reps exercises. This one is timed, unweighted or logged without a real weight.'**
  String get coachUnsupported;

  /// Stall banner title.
  ///
  /// In en, this message translates to:
  /// **'No progress for {sessions, plural, =1{1 session} other{{sessions} sessions}}'**
  String coachStalledBanner(int sessions);

  /// Regression banner title.
  ///
  /// In en, this message translates to:
  /// **'Recent sessions are down {percent}%'**
  String coachRegressedBanner(String percent);

  /// Deload recommendation.
  ///
  /// In en, this message translates to:
  /// **'Deload suggested: {weight} × {reps} for {sessions, plural, =1{1 session} other{{sessions} sessions}}, leaving 2–3 reps in the tank.'**
  String coachDeloadAdvice(String weight, int reps, int sessions);

  /// Accept the suggested deload.
  ///
  /// In en, this message translates to:
  /// **'Start deload'**
  String get coachStartDeload;

  /// Dismiss a suggestion for this workout.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get coachNotNow;

  /// Fill the set fields with the suggestion.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get coachUse;

  /// Reason while fewer than three sessions are logged (the card already shows the count).
  ///
  /// In en, this message translates to:
  /// **'Early days: add one rep to what you did last time.'**
  String get coachReasonBaselineSessions;

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Last time you hit {weight} × {reps}, the top of your range. Time to add weight.'**
  String coachReasonHitTopOfRange(String weight, int reps);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Your first set reached the top of the range, but set 2 needs {target} reps before the weight goes up.'**
  String coachReasonSecondSetShort(int target);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {reps} reps. Add one more before adding weight; your range tops out at {target}.'**
  String coachReasonClimbingReps(int reps, int target);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {reps} reps, below your range. Keep the weight and aim for {target}.'**
  String coachReasonBelowRange(int reps, int target);

  /// Coach reason: the rep range the lifter chose is above what they do lately.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {weight} × {reps}. Your own range starts at {target}, so the weight goes down to one that fits it.'**
  String coachReasonOwnRangeLighter(String weight, int reps, int target);

  /// Coach reason: a light week of a linear training block.
  ///
  /// In en, this message translates to:
  /// **'Week {week} of {weeks} of your linear block: a light one, with a rep to spare.'**
  String coachReasonBlockLight(int week, int weeks);

  /// Coach reason: a week of a linear block that asks for the lifter’s recent best.
  ///
  /// In en, this message translates to:
  /// **'Week {week} of {weeks} of your linear block: as good as your best of late.'**
  String coachReasonBlockBest(int week, int weeks);

  /// Coach reason: the last heavy week of a linear block.
  ///
  /// In en, this message translates to:
  /// **'Week {week} of {weeks} of your linear block: the heavy one. Try for a rep more than your best.'**
  String coachReasonBlockPeak(int week, int weeks);

  /// Coach reason: two sessions in a row of a linear block missed their target.
  ///
  /// In en, this message translates to:
  /// **'Two sessions in a row fell short, so the rest of the block is a step lighter.'**
  String get coachReasonBlockShort;

  /// Coach reason: first target after a linear block.
  ///
  /// In en, this message translates to:
  /// **'Your linear block is over, after {weight} for a few reps. At your usual reps, this is what that strength is worth.'**
  String coachReasonBlockDone(String weight);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Two sessions in a row under {target} reps at this weight. Drop one step and build back up.'**
  String coachReasonMissedTwice(int target);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'The next weight is a big jump ({step}), so build up to {target} reps first.'**
  String coachReasonBigStepRepsFirst(String step, int target);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'No new best in {sessions, plural, =1{1 session} other{{sessions} sessions}}.'**
  String coachReasonStalled(int sessions);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Your recent sessions are {percent}% below your best at this weight.'**
  String coachReasonRegressed(String percent);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Deload session {sessions} of {target} done. Keep this one light too.'**
  String coachReasonDeloadContinue(int sessions, int target);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Deload done. Restart just under your previous {weight}.'**
  String coachReasonDeloadDone(String weight);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'Your last session ({weight}) looked like a light day, so the suggestion builds on the one before.'**
  String coachReasonLightSessionIgnored(String weight);

  /// Reason.
  ///
  /// In en, this message translates to:
  /// **'{days} days since you last trained this, so start {percent}% lighter.'**
  String coachReasonWelcomeBack(int days, String percent);

  /// Reason, instead of coachReasonWelcomeBack when nothing lighter can be loaded (body weight, an empty bar).
  ///
  /// In en, this message translates to:
  /// **'{days} days since you last trained this, so start with fewer reps.'**
  String coachReasonWelcomeBackReps(int days);

  /// Label of the workout-screen suggestion before any working set is logged.
  ///
  /// In en, this message translates to:
  /// **'Coach · top set'**
  String get coachRowTopSet;

  /// Label of the workout-screen suggestion for a later set.
  ///
  /// In en, this message translates to:
  /// **'Coach · set {number}'**
  String coachRowSet(int number);

  /// Label of the workout-screen suggestion while deloading.
  ///
  /// In en, this message translates to:
  /// **'Coach · deload'**
  String get coachRowDeload;

  /// Screen-reader label of the Use button.
  ///
  /// In en, this message translates to:
  /// **'Fill in {weight} for {reps} reps'**
  String coachUseSemantics(String weight, int reps);

  /// Settings switch that turns the progressive-overload coach on or off.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get coachSettingTitle;

  /// Subtitle of the coach switch in Settings.
  ///
  /// In en, this message translates to:
  /// **'Suggests weights and reps from your history'**
  String get coachSettingSubtitle;

  /// Reason: the lifter's ratings made the coach more careful.
  ///
  /// In en, this message translates to:
  /// **'You rated {agreeing} of your last {sessions} suggestions too hard, so weight now goes up only after both sets reach the top of the range.'**
  String coachReasonFeedbackEasier(int agreeing, int sessions);

  /// Reason: the lifter's ratings made the coach push harder.
  ///
  /// In en, this message translates to:
  /// **'You rated {agreeing} of your last {sessions} suggestions too easy, so weight now goes up one rep short of the top of the range.'**
  String coachReasonFeedbackHarder(int agreeing, int sessions);

  /// Reason, instead of coachReasonFeedbackEasier when none of the recent ratings is "too hard" but the logged reps fell short.
  ///
  /// In en, this message translates to:
  /// **'Your recent sessions and ratings show this has been hard, so weight now goes up only after both sets reach the top of the range.'**
  String get coachReasonLoggedEasier;

  /// Reason, instead of coachReasonFeedbackHarder when none of the recent ratings is "too easy" but the logged reps beat the target.
  ///
  /// In en, this message translates to:
  /// **'Your recent sessions and ratings show room for more, so weight now goes up one rep short of the top of the range.'**
  String get coachReasonLoggedHarder;

  /// Reason: no ratings for this exercise yet; the ratings of other exercises made the coach more careful.
  ///
  /// In en, this message translates to:
  /// **'You often rate other exercises too hard, so this one adds weight carefully too.'**
  String get coachReasonPriorEasier;

  /// Reason: no ratings for this exercise yet; the ratings of other exercises made the coach push harder.
  ///
  /// In en, this message translates to:
  /// **'You often rate other exercises too easy, so this one adds weight sooner too.'**
  String get coachReasonPriorHarder;

  /// Reason: the last session was rated too hard, so the coach holds the weight instead of adding some.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {weight} × {reps}, the top of your range, but rated it too hard. The weight stays the same until it feels right.'**
  String coachReasonLastTooHard(String weight, int reps);

  /// Reason: the last session was rated too easy, so the coach adds weight instead of holding it.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {weight} × {reps} and rated it too easy, so the weight goes up now.'**
  String coachReasonLastTooEasy(String weight, int reps);

  /// Asked in the workout row after a set, about the coach's top-set suggestion, e.g. "How did 92.5 kg × 6–8 feel?".
  ///
  /// In en, this message translates to:
  /// **'How did {target} feel?'**
  String coachRateQuestion(String target);

  /// Rating chip: the suggestion was too light.
  ///
  /// In en, this message translates to:
  /// **'Too easy'**
  String get coachRateTooEasy;

  /// Rating chip: the suggestion fit.
  ///
  /// In en, this message translates to:
  /// **'About right'**
  String get coachRateRight;

  /// Rating chip: the suggestion was too heavy.
  ///
  /// In en, this message translates to:
  /// **'Too hard'**
  String get coachRateTooHard;

  /// "Too easy" inside a sentence, lower case.
  ///
  /// In en, this message translates to:
  /// **'too easy'**
  String get coachRateTooEasyInline;

  /// "About right" inside a sentence, lower case.
  ///
  /// In en, this message translates to:
  /// **'about right'**
  String get coachRateRightInline;

  /// "Too hard" inside a sentence, lower case.
  ///
  /// In en, this message translates to:
  /// **'too hard'**
  String get coachRateTooHardInline;

  /// Screen-reader label of a rating chip, e.g. "Rate 92.5 kg × 6–8 as too hard".
  ///
  /// In en, this message translates to:
  /// **'Rate {target} as {rating}'**
  String coachRateSemantics(String target, String rating);

  /// Shown after rating the suggestion.
  ///
  /// In en, this message translates to:
  /// **'Noted: {rating}. The coach uses it from your next session.'**
  String coachRatedNoted(String rating);

  /// Button that reopens the rating chips.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get coachRateChange;

  /// Coach: how much history stands behind a suggestion. The marker on the lift board and the start of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'High confidence'**
  String get coachConfidenceHigh;

  /// See coachConfidenceHigh.
  ///
  /// In en, this message translates to:
  /// **'Moderate confidence'**
  String get coachConfidenceModerate;

  /// See coachConfidenceHigh.
  ///
  /// In en, this message translates to:
  /// **'Low confidence'**
  String get coachConfidenceLow;

  /// The Why sheet's line, e.g. "Moderate confidence: 8 sessions in the last 12 weeks." reasons are the coachConfidence texts below, joined with a semicolon.
  ///
  /// In en, this message translates to:
  /// **'{level}: {reasons}.'**
  String coachConfidenceLine(String level, String reasons);

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'nothing to go on yet'**
  String get coachConfidenceUnsupported;

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'only {sessions, plural, =1{1 session} other{{sessions} sessions}} logged so far'**
  String coachConfidenceBaseline(int sessions);

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}} off, so the start is a careful guess'**
  String coachConfidenceWelcomeBack(int days);

  /// Part of coachConfidenceLine: the logged weights or reps split in two blocks that look like a change of load type or of "reps count both sides".
  ///
  /// In en, this message translates to:
  /// **'the numbers jumped, as if you now log this exercise differently'**
  String get coachConfidenceLoggingChanged;

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'{sessions, plural, =1{1 session} other{{sessions} sessions}} in the last {weeks} weeks'**
  String coachConfidenceSessions(int sessions, int weeks);

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'last trained {days, plural, =1{1 day} other{{days} days}} ago'**
  String coachConfidenceLongGap(int days);

  /// Part of coachConfidenceLine, for a bodyweight or assisted lift.
  ///
  /// In en, this message translates to:
  /// **'your last weigh-in is {days, plural, =1{1 day} other{{days} days}} old'**
  String coachConfidenceBodyWeightOld(int days);

  /// Part of coachConfidenceLine, for a bodyweight or assisted lift.
  ///
  /// In en, this message translates to:
  /// **'no weigh-in logged, so it uses the weight in your profile'**
  String get coachConfidenceBodyWeightUndated;

  /// Part of coachConfidenceLine.
  ///
  /// In en, this message translates to:
  /// **'your last rating and the reps you did point different ways'**
  String get coachConfidenceRatingDisagrees;

  /// Why sheet: heading of the section about the lifter's ratings.
  ///
  /// In en, this message translates to:
  /// **'What the coach learned'**
  String get coachLearnedTitle;

  /// Why sheet: no ratings yet.
  ///
  /// In en, this message translates to:
  /// **'After your sets, rate the suggestion (too easy, about right or too hard) and the coach tunes itself to you.'**
  String get coachLearnedNone;

  /// Why sheet: ratings lean "too hard".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rating of this exercise} other{{count} ratings of this exercise}} so far. Weight goes up more carefully for you.'**
  String coachLearnedCareful(int count);

  /// Why sheet: ratings don't lean either way enough to change the rules.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rating of this exercise} other{{count} ratings of this exercise}} so far. Not a clear lean either way yet, so the standard rules apply; your latest rating still counts.'**
  String coachLearnedStandard(int count);

  /// Why sheet: ratings lean "too easy".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rating of this exercise} other{{count} ratings of this exercise}} so far. Weight goes up sooner for you.'**
  String coachLearnedPush(int count);

  /// Why sheet: what earlier same-muscle sets have cost this lifter across past workouts; percent is formatted to a tenth (e.g. 0.9 or 0,9).
  ///
  /// In en, this message translates to:
  /// **'Your sets after other work for the same muscles were {percent}% weaker per set, over {count, plural, =1{1 workout} other{{count} workouts}}.'**
  String coachLearnedContext(String percent, int count);

  /// Why sheet: average strength drop on low-readiness days across past check-ins; percent is formatted to a tenth (e.g. 2.6 or 2,6).
  ///
  /// In en, this message translates to:
  /// **'On low days you lifted {percent}% less, {count, plural, =1{1 check-in} other{{count} check-ins}}.'**
  String coachLearnedReadinessLess(String percent, int count);

  /// Why sheet: average strength gain on low-readiness days across past check-ins; percent is formatted to a tenth.
  ///
  /// In en, this message translates to:
  /// **'On low days you lifted {percent}% more, {count, plural, =1{1 check-in} other{{count} check-ins}}.'**
  String coachLearnedReadinessMore(String percent, int count);

  /// Why sheet: low-readiness days averaged essentially no change across past check-ins.
  ///
  /// In en, this message translates to:
  /// **'On low days you lifted about the same, {count, plural, =1{1 check-in} other{{count} check-ins}}.'**
  String coachLearnedReadinessSame(int count);

  /// Coach card: the suggestion was changed by the lifter's ratings.
  ///
  /// In en, this message translates to:
  /// **'Tuned to your ratings'**
  String get coachTunedToRatings;

  /// Reason: one session below the range, and the lifter's ratings lean "too hard", so the coach steps back right away.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {reps} reps, under your target of {target}. Your ratings say ease off, so drop one step and build back up.'**
  String coachReasonMissedEaseOff(int reps, int target);

  /// Settings: title of the app language picker.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// Language picker option: follow the phone's language.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsLanguageSystem;

  /// Language picker option, written in its own language. Same in every locale.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Language picker option, written in its own language. Same in every locale.
  ///
  /// In en, this message translates to:
  /// **'Italiano'**
  String get languageItalian;

  /// Label of the workout-screen suggestion for an extra set after the usual number.
  ///
  /// In en, this message translates to:
  /// **'Coach · set {number} (optional)'**
  String coachRowSetOptional(int number);

  /// An open rep target: at least this many.
  ///
  /// In en, this message translates to:
  /// **'{reps}+'**
  String coachRepsAtLeast(int reps);

  /// Live reason: the set hit the plan.
  ///
  /// In en, this message translates to:
  /// **'Set {set} went to plan, so keep going.'**
  String coachSetOnPlan(int set);

  /// Live reason: hold the weight, target after the usual rep drop.
  ///
  /// In en, this message translates to:
  /// **'Set {set}: {reps, plural, =1{1 rep} other{{reps} reps}}. Same weight, minus your usual drop.'**
  String coachSetFatigue(int set, int reps);

  /// Live reason: predicted reps too low, so step down.
  ///
  /// In en, this message translates to:
  /// **'At this weight the next set would only reach about {target, plural, =1{1 rep} other{{target} reps}}, so go lighter.'**
  String coachSetFatigueLighter(int target);

  /// Live reason: an easy set at the top of the range.
  ///
  /// In en, this message translates to:
  /// **'Set {set} felt easy: stay here and go for the top of the range.'**
  String coachSetFeltEasy(int set);

  /// Live reason: one step back up after a cautious plan.
  ///
  /// In en, this message translates to:
  /// **'Set {set} felt easy, so undo today\'s cautious cut.'**
  String coachSetStepUp(int set);

  /// Live reason: RPE or rating above the lifter's usual.
  ///
  /// In en, this message translates to:
  /// **'Set {set} felt harder than usual, so expect one rep less.'**
  String coachSetFeltHard(int set);

  /// Live reason: short of the target, weight holds.
  ///
  /// In en, this message translates to:
  /// **'Set {set} got {reps} of {target}: same weight, a realistic target.'**
  String coachSetShortHold(int set, int reps, int target);

  /// Live reason: short of the target, step down.
  ///
  /// In en, this message translates to:
  /// **'Set {set} got {reps} of {target}, so go lighter.'**
  String coachSetShortLighter(int set, int reps, int target);

  /// Live reason: an off set after a good one.
  ///
  /// In en, this message translates to:
  /// **'Set {set} stopped at {reps, plural, =1{1 rep} other{{reps} reps}}. Rest longer and keep the weight.'**
  String coachSetFailedHold(int set, int reps);

  /// Live reason: a failed set, step down.
  ///
  /// In en, this message translates to:
  /// **'Set {set} stopped at {reps, plural, =1{1 rep} other{{reps} reps}}, so go lighter and rest longer.'**
  String coachSetFailedLighter(int set, int reps);

  /// Title of the live section of the explanation sheet.
  ///
  /// In en, this message translates to:
  /// **'Why this set'**
  String get coachWhySetTitle;

  /// Heading of the session plan in the explanation sheet, under the live set.
  ///
  /// In en, this message translates to:
  /// **'Today\'s plan'**
  String get coachSessionPlanTitle;

  /// Explanation sheet: how much lighter the next set is.
  ///
  /// In en, this message translates to:
  /// **'{step} lighter, to {weight}.'**
  String coachSetStepDownWhy(String step, String weight);

  /// Explanation sheet: the weight after a step up.
  ///
  /// In en, this message translates to:
  /// **'Back up to {weight}.'**
  String coachSetStepUpWhy(String weight);

  /// Explanation sheet: the learned rep drop. count is 1 when drop is exactly 1, else 2.
  ///
  /// In en, this message translates to:
  /// **'On this lift you usually lose {count, plural, =1{about 1 rep} other{about {drop} reps}} from one set to the next.'**
  String coachFatigueLearned(int count, String drop);

  /// Explanation sheet: the default rep drop. count is 1 when drop is exactly 1, else 2.
  ///
  /// In en, this message translates to:
  /// **'Not enough history yet, so the coach assumes you lose {count, plural, =1{about 1 rep} other{about {drop} reps}} per set.'**
  String coachFatigueDefault(int count, String drop);

  /// Explanation sheet: the learned set count.
  ///
  /// In en, this message translates to:
  /// **'You usually do {sets, plural, =1{1 working set} other{{sets} working sets}} on this lift.'**
  String coachUsualSets(int sets);

  /// Explanation sheet: the usual number of sets is done.
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, =1{That was your usual set} other{That makes your usual {sets} sets}}; one more is optional.'**
  String coachSetsDoneWhy(int sets);

  /// Why sheet: the rest the lifter set for this exercise.
  ///
  /// In en, this message translates to:
  /// **'Your own rest for this exercise: {time}.'**
  String coachRestOwnWhy(String time);

  /// Explanation sheet: the suggested rest, e.g. 2:30.
  ///
  /// In en, this message translates to:
  /// **'Suggested rest: {time}. Multi-joint lifts and hard sets get longer.'**
  String coachRestWhy(String time);

  /// Button on the live suggestion that starts the suggested rest, e.g. Rest 2:30.
  ///
  /// In en, this message translates to:
  /// **'Rest {time}'**
  String coachRestButton(String time);

  /// Screen-reader label of the rest button.
  ///
  /// In en, this message translates to:
  /// **'Start a {time} rest timer'**
  String coachRestSemantics(String time);

  /// Chip that sets the RPE of the set just logged.
  ///
  /// In en, this message translates to:
  /// **'Set {set} RPE'**
  String coachRpeChip(int set);

  /// The RPE chip once the set has an RPE, e.g. Set 1 · RPE 9.5.
  ///
  /// In en, this message translates to:
  /// **'Set {set} · RPE {rpe}'**
  String coachRpeChipValue(int set, String rpe);

  /// Shown on the Coach tab when the coach is switched off in Settings.
  ///
  /// In en, this message translates to:
  /// **'Coach is off'**
  String get coachTabOffTitle;

  /// Body of the Coach tab when the coach is off.
  ///
  /// In en, this message translates to:
  /// **'Turn it on in Settings to get a pick for your next workout and a status board for your lifts.'**
  String get coachTabOffBody;

  /// Button on the Coach tab's off state.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get coachTabOpenSettings;

  /// Title of the Coach tab card that picks the next template.
  ///
  /// In en, this message translates to:
  /// **'Next workout'**
  String get coachNextWorkout;

  /// When the picked template was last trained.
  ///
  /// In en, this message translates to:
  /// **'Last done {days, plural, =0{today} =1{yesterday} other{{days} days ago}}'**
  String coachNextLastDone(int days);

  /// The picked template has no workout in the coach's 8-week window.
  ///
  /// In en, this message translates to:
  /// **'Not done in the last 8 weeks'**
  String get coachNextNotRecent;

  /// Mean days of rest of the picked template's muscle groups (capped at 7).
  ///
  /// In en, this message translates to:
  /// **'Its muscles have rested {days, plural, =1{1 day} other{{days} days}} on average'**
  String coachNextRested(int days);

  /// Next-workout list: an exercise the coach has no first-set target for.
  ///
  /// In en, this message translates to:
  /// **'No target yet'**
  String get coachNextNoTarget;

  /// Under the next workout's targets, when the order of the template changed one of them.
  ///
  /// In en, this message translates to:
  /// **'These weights assume this order of exercises.'**
  String get coachNextOrder;

  /// Next-workout list: exercises not shown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more exercise} other{+{count} more exercises}}'**
  String coachNextMore(int count);

  /// Starts a workout from the picked template.
  ///
  /// In en, this message translates to:
  /// **'Start workout'**
  String get coachNextStart;

  /// Opens the workout already in progress.
  ///
  /// In en, this message translates to:
  /// **'Continue workout'**
  String get coachNextContinue;

  /// Next-workout card when there are no templates.
  ///
  /// In en, this message translates to:
  /// **'No templates yet'**
  String get coachNextNoTemplatesTitle;

  /// Next-workout card when there are no templates.
  ///
  /// In en, this message translates to:
  /// **'Save your workouts as templates and the coach will pick which one to train next.'**
  String get coachNextNoTemplatesBody;

  /// Button to the templates screen.
  ///
  /// In en, this message translates to:
  /// **'Open templates'**
  String get coachNextOpenTemplates;

  /// Title of the lift board on the Coach tab.
  ///
  /// In en, this message translates to:
  /// **'Your lifts'**
  String get coachBoardTitle;

  /// Subtitle of the lift board.
  ///
  /// In en, this message translates to:
  /// **'Trained in the last 8 weeks, what needs attention first'**
  String get coachBoardSubtitle;

  /// Lift board with nothing to show.
  ///
  /// In en, this message translates to:
  /// **'Lifts you train with weight and reps show up here.'**
  String get coachBoardEmpty;

  /// Lift board chip: the coach recommends a deload for this lift.
  ///
  /// In en, this message translates to:
  /// **'Deload due'**
  String get coachStatusDeloadDue;

  /// Lift board chip: the lift was not trained for a while, so the coach restarts it lighter.
  ///
  /// In en, this message translates to:
  /// **'Back from a break'**
  String get coachStatusWelcomeBack;

  /// Lift board: 4-week trend up.
  ///
  /// In en, this message translates to:
  /// **'+{percent}%'**
  String coachBoardChangeUp(String percent);

  /// Lift board: 4-week trend down.
  ///
  /// In en, this message translates to:
  /// **'−{percent}%'**
  String coachBoardChangeDown(String percent);

  /// Button on Progress → Body Weight that opens the weight log (it replaced the Weight tab).
  ///
  /// In en, this message translates to:
  /// **'Log weight'**
  String get progressLogWeight;

  /// Snackbar when starting the picked template fails.
  ///
  /// In en, this message translates to:
  /// **'Could not start the workout.'**
  String get coachNextStartFailed;

  /// Title of the weekly review card on the Coach tab.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get coachReviewTitle;

  /// Weekly review subtitle: the week's first day and the days left, today included.
  ///
  /// In en, this message translates to:
  /// **'Week of {date} · {days, plural, =1{last day} other{{days} days left}}'**
  String coachReviewWeekOf(String date, int days);

  /// Weekly review tile: workouts done this week.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get coachReviewWorkouts;

  /// Weekly review tile: the lifter's usual per week.
  ///
  /// In en, this message translates to:
  /// **'usually {count}'**
  String coachReviewUsually(String count);

  /// Weekly review tile: new personal records this week.
  ///
  /// In en, this message translates to:
  /// **'New bests'**
  String get coachReviewNewBests;

  /// Weekly review tile: lifts stalled or due a deload.
  ///
  /// In en, this message translates to:
  /// **'Stalled lifts'**
  String get coachReviewStalled;

  /// Weekly review without enough history.
  ///
  /// In en, this message translates to:
  /// **'The review compares this week with your usual once you\'ve trained in two of the last four weeks.'**
  String get coachReviewNoHistory;

  /// Weekly review, under the tiles: past deload weeks were skipped when working out the usual
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A deload week isn\'t counted in your usual.} other{{count} deload weeks aren\'t counted in your usual.}}'**
  String coachReviewDeloadLeftOut(int count);

  /// Weekly review with no suggestions.
  ///
  /// In en, this message translates to:
  /// **'Nothing to adjust this week.'**
  String get coachReviewAllGood;

  /// Weekly review section title.
  ///
  /// In en, this message translates to:
  /// **'Sets per muscle group'**
  String get coachReviewGroupsTitle;

  /// A muscle group's sets this week / its usual.
  ///
  /// In en, this message translates to:
  /// **'{sets} / {usual}'**
  String coachReviewGroupSets(int sets, String usual);

  /// Hint under the weekly review's muscle groups; never a rule.
  ///
  /// In en, this message translates to:
  /// **'A common guideline is 10–20 sets a week per muscle group. Your own usual matters more.'**
  String get coachReviewGuideline;

  /// Expands the weekly review's muscle group list.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get coachReviewShowAll;

  /// Collapses the weekly review's muscle group list.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get coachReviewShowLess;

  /// A new personal record this week.
  ///
  /// In en, this message translates to:
  /// **'New best · {exercise} {set}'**
  String coachReviewRecord(String exercise, String set);

  /// Suggestion: a muscle group well below its usual pace.
  ///
  /// In en, this message translates to:
  /// **'{group} is behind this week'**
  String coachReviewVolumeTitle(String group);

  /// Suggestion detail: sets this week and the usual per week.
  ///
  /// In en, this message translates to:
  /// **'{sets} of your usual {usual} sets so far'**
  String coachReviewVolumeBody(int sets, String usual);

  /// Suggestion detail: other groups the same workout trains.
  ///
  /// In en, this message translates to:
  /// **'Also behind: {groups}'**
  String coachReviewAlso(String groups);

  /// Suggestion: fewer workouts than usual so far this week.
  ///
  /// In en, this message translates to:
  /// **'{done} of your usual {usual} workouts'**
  String coachReviewSessionsTitle(int done, String usual);

  /// Suggestion detail: days left, today included.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Today is the last day of the week} other{{days} days left this week}}'**
  String coachReviewSessionsBody(int days);

  /// Suggestion: lifts whose coach recommends a deload.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 lift is due a deload} other{{count} lifts are due a deload}}'**
  String coachReviewDeloadTitle(int count);

  /// Suggestion detail: the lift stalled longest.
  ///
  /// In en, this message translates to:
  /// **'{exercise} has stalled for {sessions, plural, =1{1 session} other{{sessions} sessions}}'**
  String coachReviewDeloadBody(String exercise, int sessions);

  /// Suggestion action: start a copy of a logged workout.
  ///
  /// In en, this message translates to:
  /// **'Repeat the {date} workout'**
  String coachReviewRepeat(String date);

  /// Suggestion action: start a copy of a logged workout, by its name (stored or derived) and date
  ///
  /// In en, this message translates to:
  /// **'Repeat {name} ({date})'**
  String coachReviewRepeatNamed(String name, String date);

  /// Suggestion action: start a workout from a template.
  ///
  /// In en, this message translates to:
  /// **'Start {template}'**
  String coachReviewStartTemplate(String template);

  /// Suggestion action: open the exercise.
  ///
  /// In en, this message translates to:
  /// **'Open {exercise}'**
  String coachReviewOpenExercise(String exercise);

  /// Tooltip of the button that dismisses a suggestion for the week.
  ///
  /// In en, this message translates to:
  /// **'Hide until next week'**
  String get coachReviewDismiss;

  /// Reason during a deload week across lifts; days left before normal progression resumes, today included.
  ///
  /// In en, this message translates to:
  /// **'Deload week, {days, plural, =0{last day} =1{1 day left} other{{days} days left}}: 10% lighter, about a third fewer sets, 2–3 reps in the tank.'**
  String coachReasonDeloadWeek(int days);

  /// Reason, instead of coachReasonDeloadWeek when the weight stays: nothing lighter can be loaded (body weight, an empty bar), or the lift is new. 'days' = days left after today, 0 on the last one.
  ///
  /// In en, this message translates to:
  /// **'Deload week, {days, plural, =0{last day} =1{1 day left} other{{days} days left}}: same weight, fewer reps, about a third fewer sets, 2–3 reps in the tank.'**
  String coachReasonDeloadWeekReps(int days);

  /// Reason after a deload week, for a lift that wasn't stalled: it resumes at its working weight.
  ///
  /// In en, this message translates to:
  /// **'Deload week done. Back to {weight}.'**
  String coachReasonDeloadWeekDone(String weight);

  /// Title of the banner while a deload week across lifts runs.
  ///
  /// In en, this message translates to:
  /// **'Deload week'**
  String get coachDeloadWeekTitle;

  /// Deload-week banner body; date = the day normal progression resumes.
  ///
  /// In en, this message translates to:
  /// **'Every lift 10% lighter, about a third fewer sets, 2–3 reps in the tank. Normal progression resumes on {date}.'**
  String coachDeloadWeekBody(String date);

  /// Button that ends a started deload week early.
  ///
  /// In en, this message translates to:
  /// **'End deload week'**
  String get coachDeloadWeekEnd;

  /// Confirmation dialog title.
  ///
  /// In en, this message translates to:
  /// **'End the deload week today?'**
  String get coachDeloadWeekEndTitle;

  /// Confirmation dialog body.
  ///
  /// In en, this message translates to:
  /// **'From today the coach goes back to normal progression.'**
  String get coachDeloadWeekEndBody;

  /// Confirmation dialog button that ends the deload week.
  ///
  /// In en, this message translates to:
  /// **'End it'**
  String get coachDeloadWeekEndConfirm;

  /// Banner suggesting a deload week across lifts.
  ///
  /// In en, this message translates to:
  /// **'{stalled} of your {main} main lifts have stalled'**
  String coachDeloadAdviceTitle(int stalled, int main);

  /// Body of the deload-week suggestion; lifts = the stalled lifts' names.
  ///
  /// In en, this message translates to:
  /// **'{lifts}. A week 10% lighter, with about a third fewer sets, usually gets them moving again.'**
  String coachDeloadAdviceBody(String lifts);

  /// Starts a deload week across lifts today.
  ///
  /// In en, this message translates to:
  /// **'Start deload week'**
  String get coachDeloadAdviceStart;

  /// Semantics label of the deload week's calendar strip.
  ///
  /// In en, this message translates to:
  /// **'Deload days, then back to normal'**
  String get coachDeloadStripLabel;

  /// Reason when today's check-in was low because of sleep: the session starts one weight step lighter.
  ///
  /// In en, this message translates to:
  /// **'Slept badly, so start one step lighter.'**
  String get coachReasonReadinessSleep;

  /// Reason when today's check-in was low because of soreness.
  ///
  /// In en, this message translates to:
  /// **'Still sore, so start one step lighter.'**
  String get coachReasonReadinessSoreness;

  /// Reason when today's check-in was low because of energy.
  ///
  /// In en, this message translates to:
  /// **'Low on energy, so start one step lighter.'**
  String get coachReasonReadinessEnergy;

  /// Reason when several check-in answers were low.
  ///
  /// In en, this message translates to:
  /// **'A rough day, so start one step lighter.'**
  String get coachReasonReadinessSeveral;

  /// Reason when today's check-in was low but the lifter's earlier low days went fine; count = low days counted.
  ///
  /// In en, this message translates to:
  /// **'Not your best day, but your low days usually go fine ({count, plural, =1{1 so far} other{{count} so far}}), so the plan stays.'**
  String coachReasonReadinessIgnored(int count);

  /// The workout target is lighter because more sets for the same muscles come before the exercise than in the past session the plan is based on.
  ///
  /// In en, this message translates to:
  /// **'One step lighter: {sets, plural, =1{1 set} other{{sets} sets}} for the same muscles before this today, {last} in the session it builds on.'**
  String coachReasonContextLighter(int sets, int last);

  /// The workout target is heavier because fewer sets for the same muscles come before the exercise than in the past session the plan is based on.
  ///
  /// In en, this message translates to:
  /// **'One step heavier: {sets, plural, =0{no sets} =1{1 set} other{{sets} sets}} for the same muscles before this today, {last} in the session it builds on.'**
  String coachReasonContextHeavier(int sets, int last);

  /// Shown in the Why sheet when the exercise comes at a different point of the workout but the target doesn't change.
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, =0{No sets} =1{1 set} other{{sets} sets}} for the same muscles before this today, {last} in the session it builds on. That doesn\'t call for another weight, so the plan stays.'**
  String coachReasonContextIgnored(int sets, int last);

  /// Title of the readiness check-in at the start of a workout.
  ///
  /// In en, this message translates to:
  /// **'How do you feel today?'**
  String get readinessTitle;

  /// Explains the readiness check-in.
  ///
  /// In en, this message translates to:
  /// **'Three taps. On a rough day the coach starts you one step lighter.'**
  String get readinessSubtitle;

  /// Readiness question label: how they slept.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get readinessSleep;

  /// Sleep answer 1 of 3.
  ///
  /// In en, this message translates to:
  /// **'Poorly'**
  String get readinessSleepBad;

  /// Sleep answer 2 of 3.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get readinessSleepOk;

  /// Sleep answer 3 of 3.
  ///
  /// In en, this message translates to:
  /// **'Well'**
  String get readinessSleepGood;

  /// Readiness question label: muscle soreness.
  ///
  /// In en, this message translates to:
  /// **'Soreness'**
  String get readinessSoreness;

  /// Soreness answer 1 of 3 (worst).
  ///
  /// In en, this message translates to:
  /// **'Very sore'**
  String get readinessSorenessBad;

  /// Soreness answer 2 of 3.
  ///
  /// In en, this message translates to:
  /// **'A bit'**
  String get readinessSorenessOk;

  /// Soreness answer 3 of 3 (best).
  ///
  /// In en, this message translates to:
  /// **'Fresh'**
  String get readinessSorenessGood;

  /// Readiness question label: energy.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get readinessEnergy;

  /// Energy answer 1 of 3.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get readinessEnergyBad;

  /// Energy answer 2 of 3.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get readinessEnergyOk;

  /// Energy answer 3 of 3.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get readinessEnergyGood;

  /// Skips the readiness check-in for this workout.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get readinessSkip;

  /// Saves the readiness check-in.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get readinessSave;

  /// Settings switch for the readiness check-in.
  ///
  /// In en, this message translates to:
  /// **'Ask how I feel before workouts'**
  String get readinessSettingTitle;

  /// Subtitle of the readiness check-in switch.
  ///
  /// In en, this message translates to:
  /// **'Sleep, soreness, energy: a rough day starts one step lighter'**
  String get readinessSettingSubtitle;

  /// Button/list tile: deletes the lifter's ratings of the coach's suggestions.
  ///
  /// In en, this message translates to:
  /// **'Reset what the coach learned'**
  String get coachResetTitle;

  /// Subtitle of the global reset in Settings.
  ///
  /// In en, this message translates to:
  /// **'Deletes your ratings of its suggestions'**
  String get coachResetAllSubtitle;

  /// Title of the reset confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Reset what the coach learned?'**
  String get coachResetConfirmTitle;

  /// Body of the per-exercise reset confirmation.
  ///
  /// In en, this message translates to:
  /// **'Your {count, plural, =1{rating} other{{count} ratings}} of the suggestions for {exercise} will be deleted, and the coach goes back to its standard rules for it. Your workouts stay. Settings → Backups can undo this for 7 days.'**
  String coachResetExerciseBody(int count, String exercise);

  /// Body of the global reset confirmation.
  ///
  /// In en, this message translates to:
  /// **'All {count, plural, =1{1 rating} other{{count} ratings}} of the coach\'s suggestions will be deleted, and it goes back to its standard rules. Your workouts and check-ins stay. Settings → Backups can undo this for 7 days.'**
  String coachResetAllBody(int count);

  /// Shown instead of the reset dialog when there is nothing to reset.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet: the coach is on its standard rules.'**
  String get coachResetNothing;

  /// Confirms the reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get coachResetConfirm;

  /// Snackbar after a reset.
  ///
  /// In en, this message translates to:
  /// **'The coach starts fresh.'**
  String get coachResetDone;

  /// Snackbar when a coach reset fails.
  ///
  /// In en, this message translates to:
  /// **'The reset failed, nothing was changed: {error}'**
  String coachResetFailed(String error);

  /// Startup splash text.
  ///
  /// In en, this message translates to:
  /// **'Loading PlateLog...'**
  String get appLoading;

  /// Startup error title.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize app'**
  String get appInitFailed;

  /// Startup error body.
  ///
  /// In en, this message translates to:
  /// **'Please restart the application'**
  String get appInitRestart;

  /// Safe mode screen title, shown when a database upgrade failed
  ///
  /// In en, this message translates to:
  /// **'PlateLog couldn’t update its data'**
  String get safeModeTitle;

  /// Safe mode screen explanation
  ///
  /// In en, this message translates to:
  /// **'This version of the app needed to update how your data is stored, and the update failed. Your data was put back exactly as it was, so nothing is lost. Export the database file to keep a copy, and send the error below to the developer. Updating the app again may fix it.'**
  String get safeModeBody;

  /// Safe mode explanation when the file could not be opened at all (no upgrade was running)
  ///
  /// In en, this message translates to:
  /// **'PlateLog couldn’t open the file that holds your data. It was left as it is. Export it to keep a copy, and send the error below to the developer.'**
  String get safeModeBodyOpen;

  /// Safe mode button
  ///
  /// In en, this message translates to:
  /// **'Export database file'**
  String get safeModeExport;

  /// Safe mode snackbar after export
  ///
  /// In en, this message translates to:
  /// **'Saved to {location}'**
  String safeModeExported(String location);

  /// Safe mode button
  ///
  /// In en, this message translates to:
  /// **'Copy the error'**
  String get safeModeCopyError;

  /// Safe mode snackbar
  ///
  /// In en, this message translates to:
  /// **'Error copied'**
  String get safeModeCopied;

  /// Retry button.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// Bottom bar tab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom bar tab.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get navWorkout;

  /// Bottom bar tab.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get navExercises;

  /// Bottom bar tab.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get navProgress;

  /// Opens the home layout editor.
  ///
  /// In en, this message translates to:
  /// **'Customise home'**
  String get homeCustomise;

  /// Home greeting.
  ///
  /// In en, this message translates to:
  /// **'Welcome back, {name}!'**
  String homeWelcome(String name);

  /// Home: latest body weight with unit.
  ///
  /// In en, this message translates to:
  /// **'Current weight: {weight}'**
  String homeCurrentWeight(String weight);

  /// Home card title.
  ///
  /// In en, this message translates to:
  /// **'Active Workout'**
  String get homeActiveWorkout;

  /// Home card line while a workout runs.
  ///
  /// In en, this message translates to:
  /// **'Workout in Progress'**
  String get homeWorkoutInProgress;

  /// Elapsed time of the workout in progress.
  ///
  /// In en, this message translates to:
  /// **'Duration: {duration}'**
  String homeDuration(String duration);

  /// Returns to the workout in progress.
  ///
  /// In en, this message translates to:
  /// **'Continue Workout'**
  String get commonContinueWorkout;

  /// Home card title with no workout running.
  ///
  /// In en, this message translates to:
  /// **'Ready to work out?'**
  String get homeReady;

  /// Home card body.
  ///
  /// In en, this message translates to:
  /// **'Start a new workout session to track your progress.'**
  String get homeReadyBody;

  /// Starts a new empty workout.
  ///
  /// In en, this message translates to:
  /// **'Start Workout'**
  String get commonStartWorkout;

  /// Home section title.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get homeQuickActions;

  /// Quick action.
  ///
  /// In en, this message translates to:
  /// **'Log Weight'**
  String get homeLogWeight;

  /// Shortcut in the menu of the app's icon on the home screen; at most about 10 to 15 letters.
  ///
  /// In en, this message translates to:
  /// **'Add food'**
  String get shortcutFood;

  /// Quick action.
  ///
  /// In en, this message translates to:
  /// **'View Progress'**
  String get homeViewProgress;

  /// Quick action.
  ///
  /// In en, this message translates to:
  /// **'Browse Exercises'**
  String get homeBrowseExercises;

  /// Settings screen title and links.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get commonSettings;

  /// Workout templates.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get commonTemplates;

  /// Home section title.
  ///
  /// In en, this message translates to:
  /// **'Recent Workouts'**
  String get homeRecentWorkouts;

  /// Name shown for a workout without a name.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get commonWorkoutUnnamed;

  /// Short duration.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m'**
  String durationHoursMinutes(int hours, int minutes);

  /// Short duration under an hour.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String durationMinutes(int minutes);

  /// Relative date.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get commonToday;

  /// Relative date.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get commonYesterday;

  /// Relative date within a week.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day ago} other{{days} days ago}}'**
  String commonDaysAgo(int days);

  /// Home with every section hidden.
  ///
  /// In en, this message translates to:
  /// **'Your home screen is empty'**
  String get homeEmptyTitle;

  /// Home with every section hidden.
  ///
  /// In en, this message translates to:
  /// **'Every section is hidden. Turn some back on to see them here.'**
  String get homeEmptyBody;

  /// Overflow menu tooltip.
  ///
  /// In en, this message translates to:
  /// **'Workout options'**
  String get workoutOptions;

  /// Finishes the workout (menu and dialog title).
  ///
  /// In en, this message translates to:
  /// **'Complete Workout'**
  String get workoutComplete;

  /// Discards the workout (menu, dialog title, confirm).
  ///
  /// In en, this message translates to:
  /// **'Cancel Workout'**
  String get workoutCancel;

  /// Workout tab with nothing running.
  ///
  /// In en, this message translates to:
  /// **'No Active Workout'**
  String get workoutNoneActive;

  /// Workout tab with nothing running.
  ///
  /// In en, this message translates to:
  /// **'Start a new workout to begin tracking your exercises'**
  String get workoutNoneActiveBody;

  /// Opens templates to start from one.
  ///
  /// In en, this message translates to:
  /// **'Start from Template'**
  String get workoutStartFromTemplate;

  /// Header button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Add exercise'**
  String get workoutAddExerciseTooltip;

  /// Header button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Add superset'**
  String get workoutAddSupersetTooltip;

  /// Workout header count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exercise} other{{count} exercises}}'**
  String workoutExerciseCount(int count);

  /// Workout header count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set} other{{count} sets}}'**
  String workoutSetCount(int count);

  /// Empty workout.
  ///
  /// In en, this message translates to:
  /// **'Add your first exercise'**
  String get workoutEmptyTitle;

  /// Empty workout.
  ///
  /// In en, this message translates to:
  /// **'Tap the + button to get started'**
  String get workoutEmptyBody;

  /// Empty workout button.
  ///
  /// In en, this message translates to:
  /// **'Add First Exercise'**
  String get workoutAddFirstExercise;

  /// Label of a grouped block of exercises.
  ///
  /// In en, this message translates to:
  /// **'Superset'**
  String get workoutSuperset;

  /// Rest timer button and sheet title.
  ///
  /// In en, this message translates to:
  /// **'Rest Timer'**
  String get restTimerTitle;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the set: {error}'**
  String workoutSetSaveFailed(String error);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the set: {error}'**
  String workoutSetDeleteFailed(String error);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not finish the workout: {error}'**
  String workoutFinishFailed(String error);

  /// Dialog title when finishing a workout without sets.
  ///
  /// In en, this message translates to:
  /// **'Finish an empty workout?'**
  String get workoutDiscardEmptyTitle;

  /// Dialog body when finishing a workout without sets.
  ///
  /// In en, this message translates to:
  /// **'This workout has no sets. Discard it, or keep logging?'**
  String get workoutDiscardEmptyBody;

  /// Button: delete the empty workout.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get workoutDiscard;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the template: {error}'**
  String templatesDeleteFailed(String error);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save: {error}'**
  String commonSaveFailed(String error);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not log the warm-ups: {error}'**
  String workoutWarmupsFailed(String error);

  /// Complete dialog body.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to complete this workout?'**
  String get workoutCompleteConfirm;

  /// Cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Confirms completing the workout.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get workoutCompleteConfirmButton;

  /// Snackbar after completing.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup failed — your workout is saved.'**
  String get workoutBackupFailed;

  /// Snackbar action.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get commonDetails;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Backup failed'**
  String get workoutBackupFailedTitle;

  /// Snackbar when the new auto-backup shrank by more than half
  ///
  /// In en, this message translates to:
  /// **'This backup holds far less than the last one: {what}. Every older backup was kept. See Settings → Backups.'**
  String workoutBackupShrank(String what);

  /// Workout screen header for a workout logged after the fact
  ///
  /// In en, this message translates to:
  /// **'Logging {date}, {time}'**
  String workoutBackfillHeader(String date, String time);

  /// Finish dialog field for a past workout
  ///
  /// In en, this message translates to:
  /// **'How long it took'**
  String get workoutBackfillDuration;

  /// Unit after the duration field
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get workoutBackfillMinutes;

  /// Fallback error text.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get commonUnknownError;

  /// OK button.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// Cancel dialog body.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel this workout? All progress will be lost.'**
  String get workoutCancelConfirm;

  /// Keeps the workout instead of cancelling.
  ///
  /// In en, this message translates to:
  /// **'Keep Workout'**
  String get workoutKeep;

  /// Exercise picker title.
  ///
  /// In en, this message translates to:
  /// **'Add Exercise'**
  String get workoutAddExercise;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'{exercise} added to workout'**
  String workoutExerciseAdded(String exercise);

  /// Superset picker title.
  ///
  /// In en, this message translates to:
  /// **'Add Superset'**
  String get workoutAddSuperset;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'{count} exercises added as a superset'**
  String workoutSupersetAdded(int count);

  /// Menu item to put an exercise in a superset.
  ///
  /// In en, this message translates to:
  /// **'Group with…'**
  String get workoutGroupWith;

  /// RPE chip with a value.
  ///
  /// In en, this message translates to:
  /// **'RPE {value}'**
  String setRpeValue(String value);

  /// Set form title and button.
  ///
  /// In en, this message translates to:
  /// **'Add Set'**
  String get setAdd;

  /// Rate of perceived exertion chip.
  ///
  /// In en, this message translates to:
  /// **'RPE'**
  String get setRpe;

  /// Marks a set as warm-up.
  ///
  /// In en, this message translates to:
  /// **'Warm-up'**
  String get setWarmup;

  /// Weight field label / column.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get setWeight;

  /// Plate calculator tooltip and title.
  ///
  /// In en, this message translates to:
  /// **'Plate calculator'**
  String get plateCalculatorTitle;

  /// Field validation.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get validationRequired;

  /// Field validation.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get validationInvalid;

  /// Reps field label / column.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get setReps;

  /// Workout screen, above the sets of the exercise's previous session.
  ///
  /// In en, this message translates to:
  /// **'Last time · {days, plural, =0{today} =1{yesterday} other{{days} days ago}}'**
  String lastSessionAgo(int days);

  /// lastSessionAgo with a date: for a past workout logged later, where days ago would mislead.
  ///
  /// In en, this message translates to:
  /// **'Last time · {date}'**
  String lastSessionOn(String date);

  /// Short label of the partial-reps field, where three fields share a row.
  ///
  /// In en, this message translates to:
  /// **'Part.'**
  String get setPartialsShort;

  /// Partial reps field.
  ///
  /// In en, this message translates to:
  /// **'Partials'**
  String get setPartials;

  /// Duration field.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get setMinutes;

  /// Duration field.
  ///
  /// In en, this message translates to:
  /// **'Seconds'**
  String get setSeconds;

  /// Seconds validation.
  ///
  /// In en, this message translates to:
  /// **'Max 59'**
  String get validationMax59;

  /// Notes field.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get setNotesOptional;

  /// Chip that opens the notes field of a set.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get setNoteChip;

  /// Chip that writes the last set's weight into the field.
  ///
  /// In en, this message translates to:
  /// **'Same as last: {weight}'**
  String setSameAsLast(String weight);

  /// Before the first set of today: chip that writes the weight of last time's first set into the field.
  ///
  /// In en, this message translates to:
  /// **'Last time: {weight}'**
  String setLastTime(String weight);

  /// Tooltip of a set of last time: a tap writes its weight and reps into the fields.
  ///
  /// In en, this message translates to:
  /// **'Copy to the fields'**
  String get lastSessionFill;

  /// In a superset, after a set: button that goes on to the next exercise.
  ///
  /// In en, this message translates to:
  /// **'Next: {exercise}'**
  String setNextExercise(String exercise);

  /// Title of the question before saving a set whose weight or reps are far over anything logged of the exercise.
  ///
  /// In en, this message translates to:
  /// **'Is that right?'**
  String get oddSetTitle;

  /// Under the weight or the reps just typed, in the question whether they are right.
  ///
  /// In en, this message translates to:
  /// **'The most on this exercise so far: {most}'**
  String oddSetMost(String most);

  /// Button that goes back to the fields, nothing saved.
  ///
  /// In en, this message translates to:
  /// **'Correct it'**
  String get oddSetCorrect;

  /// Message after starting the rest from another screen, where no timer shows. The time is like 1:30.
  ///
  /// In en, this message translates to:
  /// **'Rest started: {time}'**
  String setRestStarted(String time);

  /// Size of a step of the reps buttons, shown as ±1 rep.
  ///
  /// In en, this message translates to:
  /// **'1 rep'**
  String get setStepOneRep;

  /// Screen-reader text of the minus button: Weight: 2.5 kg less.
  ///
  /// In en, this message translates to:
  /// **'{field}: {amount} less'**
  String setStepLess(String field, String amount);

  /// Screen-reader text of the plus button: Weight: 2.5 kg more.
  ///
  /// In en, this message translates to:
  /// **'{field}: {amount} more'**
  String setStepMore(String field, String amount);

  /// Clears a form or value.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// In a superset, after a set: chip that starts a short rest.
  ///
  /// In en, this message translates to:
  /// **'Quick Rest ({seconds}s)'**
  String setQuickRest(int seconds);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Set added successfully!'**
  String get setAdded;

  /// Snackbar action.
  ///
  /// In en, this message translates to:
  /// **'Start Rest Timer'**
  String get setStartRest;

  /// Position of an exercise in its superset.
  ///
  /// In en, this message translates to:
  /// **'Superset {position}/{size}'**
  String setsSupersetPosition(int position, int size);

  /// Overflow tooltip.
  ///
  /// In en, this message translates to:
  /// **'Exercise options'**
  String get setsExerciseOptions;

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'See stats'**
  String get setsSeeStats;

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'Add warm-up sets'**
  String get setsAddWarmups;

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'Remove from superset'**
  String get setsRemoveFromSuperset;

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'Remove from workout'**
  String get setsRemoveFromWorkout;

  /// Column header: set number.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get setsColumnSet;

  /// Column header.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get setsColumnDuration;

  /// Empty exercise card.
  ///
  /// In en, this message translates to:
  /// **'No sets recorded yet'**
  String get setsNone;

  /// Overflow tooltip.
  ///
  /// In en, this message translates to:
  /// **'Set options'**
  String get setsSetOptions;

  /// Edit action.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// Delete action.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// Badge on a personal-record set.
  ///
  /// In en, this message translates to:
  /// **'New best'**
  String get setsNewBest;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete Set'**
  String get setsDeleteTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete set {number}?'**
  String setsDeleteBody(int number);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Remove Exercise'**
  String get setsRemoveExerciseTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Remove {exercise} from this workout?'**
  String setsRemoveExerciseBody(String exercise);

  /// Remove action.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// Short duration in seconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String durationSeconds(int seconds);

  /// Resumes the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get restResume;

  /// Close button.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// Rest timer: saves the chosen time as the rest of this exercise.
  ///
  /// In en, this message translates to:
  /// **'Keep {time} for {exercise}'**
  String restKeepFor(String time, String exercise);

  /// Rest timer: the time shown is the one saved for this exercise.
  ///
  /// In en, this message translates to:
  /// **'Your rest for {exercise}'**
  String restOwnFor(String exercise);

  /// Starts the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Start Timer'**
  String get restStart;

  /// Rest timer sheet: the notification permission is off. Next to restAlertAllow.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off: no alert outside the app.'**
  String get restAlertBlocked;

  /// Rest timer sheet: the exact alarm permission (Alarms & reminders) is off. Next to restAlertAllow.
  ///
  /// In en, this message translates to:
  /// **'Outside the app, the alert can come late or be missed.'**
  String get restAlertLate;

  /// Rest timer sheet: button that opens the system setting which fixes the alert.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get restAlertAllow;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Close (timer keeps running)'**
  String get restCloseKeepsRunning;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Change time'**
  String get restChangeTime;

  /// Pauses the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get restPause;

  /// Stops the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Stop rest'**
  String get restStop;

  /// Rest finished title.
  ///
  /// In en, this message translates to:
  /// **'Rest Complete!'**
  String get restComplete;

  /// Rest finished body.
  ///
  /// In en, this message translates to:
  /// **'{duration} rest finished'**
  String restFinishedBody(String duration);

  /// Done button.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// Restarts the timer.
  ///
  /// In en, this message translates to:
  /// **'Start New Timer'**
  String get restStartNew;

  /// RPE picker title.
  ///
  /// In en, this message translates to:
  /// **'Effort (RPE)'**
  String get rpeTitle;

  /// RPE picker hint.
  ///
  /// In en, this message translates to:
  /// **'10 = nothing left · 9 = one more rep · 8 = two more'**
  String get rpeHint;

  /// Header clock semantics.
  ///
  /// In en, this message translates to:
  /// **'Rest finished'**
  String get restFinished;

  /// Header clock label.
  ///
  /// In en, this message translates to:
  /// **'Rest done!'**
  String get restDone;

  /// Weight unit option.
  ///
  /// In en, this message translates to:
  /// **'Pounds (lbs)'**
  String get settingsPounds;

  /// About row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Add your weekly goal and 12-week grid to the home screen'**
  String get settingsWidgetBody;

  /// Add button.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// Required credit.
  ///
  /// In en, this message translates to:
  /// **'Anatomical illustrations by Ryan Graves, licensed under CC BY 4.0'**
  String get settingsArtworkBody;

  /// Backup time.
  ///
  /// In en, this message translates to:
  /// **'Yesterday at {clock}'**
  String settingsTimeYesterday(String clock);

  /// Backup time.
  ///
  /// In en, this message translates to:
  /// **'{date} at {clock}'**
  String settingsTimeDate(String date, String clock);

  /// Restore dialog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 measurement} other{{count} measurements}}'**
  String settingsBackupMeasurements(int count);

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Everything (JSON)'**
  String get exportJson;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'every table, the format to keep for a full backup'**
  String get exportJsonBody;

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Sets (CSV)'**
  String get exportSets;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'one row per logged set'**
  String get exportSetsBody;

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Workouts (CSV)'**
  String get exportWorkouts;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'one row per completed workout'**
  String get exportWorkoutsBody;

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Body weight (CSV)'**
  String get exportWeight;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'one row per weight entry'**
  String get exportWeightBody;

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Measurements (CSV)'**
  String get exportMeasurements;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'one row per body measurement'**
  String get exportMeasurementsBody;

  /// Export format.
  ///
  /// In en, this message translates to:
  /// **'Workout report (PDF)'**
  String get exportPdf;

  /// Export format description.
  ///
  /// In en, this message translates to:
  /// **'a printable history of your workouts'**
  String get exportPdfBody;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get settingsProfile;

  /// Profile name label.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get settingsName;

  /// Profile label.
  ///
  /// In en, this message translates to:
  /// **'Current Weight'**
  String get settingsCurrentWeight;

  /// Tooltip of a three-dot menu button.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get commonMoreOptions;

  /// No value yet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get commonNotSet;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get settingsUnits;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Weight Unit'**
  String get settingsWeightUnit;

  /// Weight unit option.
  ///
  /// In en, this message translates to:
  /// **'Kilograms (kg)'**
  String get settingsKilograms;

  /// Setting and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Default bar weight'**
  String get settingsDefaultBar;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Used by the plate calculator for exercises that don\'t set their own'**
  String get settingsDefaultBarBody;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get settingsGoals;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Weekly workout goal'**
  String get settingsWeeklyGoal;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Drives the progress ring on the home screen'**
  String get settingsWeeklyGoalBody;

  /// Weekly goal value.
  ///
  /// In en, this message translates to:
  /// **'{goal} / week'**
  String settingsGoalPerWeek(int goal);

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Target body weight'**
  String get settingsTargetWeight;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Tracked on the Body Weight tab and the home screen'**
  String get settingsTargetWeightBody;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Workout'**
  String get settingsWorkoutSection;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Track partial reps'**
  String get settingsPartials;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Shown on the set; not counted in volume, 1RM or records'**
  String get settingsPartialsBody;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Track effort (RPE)'**
  String get settingsRpe;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Rate each set 6–10'**
  String get settingsRpeBody;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Workout reminder'**
  String get settingsWorkoutReminder;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Weigh-in reminder'**
  String get settingsWeighInReminder;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Notification sound'**
  String get settingsNotificationSound;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders, and the rest timer unless it has an alert of its own. Vibration stays on.'**
  String get settingsNotificationSoundBody;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Exercise Library'**
  String get settingsExerciseLibrary;

  /// Exercise categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get commonCategories;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}} · add, rename, recolour or remove'**
  String settingsCategoriesBody(int count);

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// Theme option.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsThemeLight;

  /// Theme option.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsThemeDark;

  /// Theme option.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsThemeSystem;

  /// Settings subsection.
  ///
  /// In en, this message translates to:
  /// **'Colours'**
  String get settingsColours;

  /// Reset to defaults.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// Colours help.
  ///
  /// In en, this message translates to:
  /// **'The accent seeds the whole palette; the highlight is the secondary colour. Light and dark are set separately.'**
  String get settingsColoursBody;

  /// Colour setting.
  ///
  /// In en, this message translates to:
  /// **'Accent · Light'**
  String get settingsAccentLight;

  /// Colour setting.
  ///
  /// In en, this message translates to:
  /// **'Highlight · Light'**
  String get settingsHighlightLight;

  /// Colour setting.
  ///
  /// In en, this message translates to:
  /// **'Accent · Dark'**
  String get settingsAccentDark;

  /// Colour setting.
  ///
  /// In en, this message translates to:
  /// **'Highlight · Dark'**
  String get settingsHighlightDark;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// About row.
  ///
  /// In en, this message translates to:
  /// **'App Version'**
  String get settingsAppVersion;

  /// System health screen: title of the screen and of its row in Settings, About.
  ///
  /// In en, this message translates to:
  /// **'System health'**
  String get healthTitle;

  /// System health screen: subtitle of its row in Settings, About.
  ///
  /// In en, this message translates to:
  /// **'Database, backups and permissions, with diagnostics to copy'**
  String get healthTileBody;

  /// System health screen: a value the phone did not give.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get healthUnknown;

  /// System health screen: row, the number of the database schema.
  ///
  /// In en, this message translates to:
  /// **'Database version'**
  String get healthSchema;

  /// System health screen: row.
  ///
  /// In en, this message translates to:
  /// **'Database size'**
  String get healthDatabaseSize;

  /// System health screen: row, free space on the phone.
  ///
  /// In en, this message translates to:
  /// **'Free storage'**
  String get healthFreeStorage;

  /// System health screen: section with a button that looks for problems in the database.
  ///
  /// In en, this message translates to:
  /// **'Data check'**
  String get healthCheckTitle;

  /// System health screen: explains the data check.
  ///
  /// In en, this message translates to:
  /// **'Looks for damage and leftovers in the database. It changes nothing.'**
  String get healthCheckBody;

  /// System health screen: button that runs the data check.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get healthCheckButton;

  /// System health screen: the data check passed.
  ///
  /// In en, this message translates to:
  /// **'No problems found'**
  String get healthCheckClean;

  /// System health screen: the data check found something; the list follows.
  ///
  /// In en, this message translates to:
  /// **'Problems found'**
  String get healthCheckFound;

  /// System health screen: the data check itself threw.
  ///
  /// In en, this message translates to:
  /// **'The check did not finish: {error}'**
  String healthCheckFailed(String error);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'The database file is damaged'**
  String get healthFindIntegrity;

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set without its workout} other{{count} sets without their workout}}'**
  String healthFindSetWithoutWorkout(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set without its exercise} other{{count} sets without their exercise}}'**
  String healthFindSetWithoutExercise(int count);

  /// System health screen: data check finding, rows that hold a workout's supersets and planned sets.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 superset or plan entry without its workout or exercise} other{{count} superset or plan entries without their workout or exercise}}'**
  String healthFindGroup(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 coach rating without its workout or exercise} other{{count} coach ratings without their workout or exercise}}'**
  String healthFindFeedback(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 readiness check-in without its workout} other{{count} readiness check-ins without their workout}}'**
  String healthFindReadiness(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 template with a missing exercise} other{{count} templates with a missing exercise}}'**
  String healthFindTemplate(int count);

  /// System health screen: data check finding, more than one is a problem.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workout in progress at once} other{{count} workouts in progress at once}}'**
  String healthFindActive(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set dated in the future} other{{count} sets dated in the future}}'**
  String healthFindFuture(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 duplicate set number} other{{count} duplicate set numbers}}'**
  String healthFindDuplicate(int count);

  /// System health screen: data check note, not a problem.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 finished workout without sets (allowed)} other{{count} finished workouts without sets (allowed)}}'**
  String healthFindEmpty(int count);

  /// System health screen: the last backup has no check on record.
  ///
  /// In en, this message translates to:
  /// **'Written before the app checked its backups'**
  String get healthBackupUnchecked;

  /// System health screen: row, the dated backup copies.
  ///
  /// In en, this message translates to:
  /// **'Daily copies'**
  String get healthCopies;

  /// System health screen: no dated copy on record.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get healthCopiesNone;

  /// System health screen: dated copies the app wrote and how many files are still there.
  ///
  /// In en, this message translates to:
  /// **'{recorded} on record, {present} still in the folder'**
  String healthCopiesValue(int recorded, int present);

  /// System health screen: dated copies when storage did not answer.
  ///
  /// In en, this message translates to:
  /// **'{recorded} on record; the folder could not be checked'**
  String healthCopiesUnknown(int recorded);

  /// System health screen: dated copies while the files are being looked for.
  ///
  /// In en, this message translates to:
  /// **'{recorded} on record, checking the folder…'**
  String healthCopiesChecking(int recorded);

  /// System health screen: row, the last test restore that passed.
  ///
  /// In en, this message translates to:
  /// **'Test restore'**
  String get healthTrial;

  /// System health screen: no test restore passed yet.
  ///
  /// In en, this message translates to:
  /// **'Never run'**
  String get healthTrialNever;

  /// System health screen: row, how many database snapshots the app keeps.
  ///
  /// In en, this message translates to:
  /// **'Safety copies in the app'**
  String get healthSnapshots;

  /// System health screen: no Undo on offer in Settings, Backups.
  ///
  /// In en, this message translates to:
  /// **'Nothing to undo'**
  String get healthUndoNone;

  /// System health screen: section heading: storage and permissions.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get healthPhone;

  /// System health screen: row, the notification permission.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get healthNotifications;

  /// System health screen: row, Android's "Alarms & reminders" permission.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms'**
  String get healthExactAlarms;

  /// System health screen: a permission is on; in Italian agrees with Notifiche and Sveglie esatte.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get healthAllowed;

  /// System health screen: the notification permission is off.
  ///
  /// In en, this message translates to:
  /// **'Blocked: no rest alerts or reminders'**
  String get healthNotificationsOff;

  /// System health screen: the exact alarm permission is off.
  ///
  /// In en, this message translates to:
  /// **'Not allowed: the rest alert can come late'**
  String get healthExactAlarmsOff;

  /// System health screen: the coach is on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get healthOn;

  /// System health screen: section with the text to copy.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get healthDiagnostics;

  /// System health screen: says what Copy diagnostics holds.
  ///
  /// In en, this message translates to:
  /// **'Copies exactly the text below: versions, sizes, times, check results and settings. No exercise names, workouts or notes. Nothing is sent.'**
  String get healthDiagnosticsBody;

  /// System health screen: checkbox.
  ///
  /// In en, this message translates to:
  /// **'Include counts'**
  String get healthCounts;

  /// System health screen: subtitle of the counts checkbox.
  ///
  /// In en, this message translates to:
  /// **'How many workouts, sets, exercises, templates and weight entries you have'**
  String get healthCountsBody;

  /// System health screen: button.
  ///
  /// In en, this message translates to:
  /// **'Copy diagnostics'**
  String get healthCopy;

  /// System health screen: message after copying.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics copied'**
  String get healthCopied;

  /// About row.
  ///
  /// In en, this message translates to:
  /// **'Data Storage'**
  String get settingsDataStorage;

  /// About row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Local SQLite Database'**
  String get settingsDataStorageBody;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get settingsInfo;

  /// Settings, About: adds the widget with today's habits to the phone's home screen.
  ///
  /// In en, this message translates to:
  /// **'Habits widget'**
  String get settingsHabitsWidget;

  /// Under settingsHabitsWidget.
  ///
  /// In en, this message translates to:
  /// **'Add today\'s habits to the home screen'**
  String get settingsHabitsWidgetBody;

  /// About row.
  ///
  /// In en, this message translates to:
  /// **'Home screen widget'**
  String get settingsWidget;

  /// About row.
  ///
  /// In en, this message translates to:
  /// **'Muscle map artwork'**
  String get settingsArtwork;

  /// Settings section.
  ///
  /// In en, this message translates to:
  /// **'Data Management'**
  String get settingsDataManagement;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup'**
  String get settingsAutoBackup;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'After each workout, to Downloads/PlateLog'**
  String get settingsAutoBackupBody;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {time}'**
  String settingsLastBackup(String time);

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Off — only manual exports are written'**
  String get settingsAutoBackupOff;

  /// Settings → Backups screen title and its entry in Data management
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get backupsTitle;

  /// Subtitle of the Backups entry in Settings
  ///
  /// In en, this message translates to:
  /// **'Daily copies, back up now, undo a restore'**
  String get settingsBackupsBody;

  /// Backups screen, before the first backup
  ///
  /// In en, this message translates to:
  /// **'No automatic backup yet'**
  String get backupsNever;

  /// Backups screen button
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupsNow;

  /// Snackbar after Back up now
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupsSaved;

  /// SnackBar when Back up now fails, with the reason
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupsFailed(String error);

  /// Settings, Backups: the last backup file was read back and holds what was written; time is like "Today at 18:04"
  ///
  /// In en, this message translates to:
  /// **'Last verified backup: {time}'**
  String backupsVerified(String time);

  /// Settings, Backups: the last backup failed its check; the reason follows on the next line
  ///
  /// In en, this message translates to:
  /// **'Backup not verified: {time}'**
  String backupsNotVerified(String time);

  /// Settings, Backups: card about encrypting the backup files.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backups'**
  String get backupLockTitle;

  /// The card while backups are not encrypted.
  ///
  /// In en, this message translates to:
  /// **'Lock the backup files with a passphrase. Without one, any app that can read your Downloads can read them.'**
  String get backupLockOff;

  /// The card while backups are encrypted.
  ///
  /// In en, this message translates to:
  /// **'On. Every new backup needs your passphrase to be opened on another phone.'**
  String get backupLockOn;

  /// The card when encryption is on but the key is not on this phone.
  ///
  /// In en, this message translates to:
  /// **'The key isn’t on this phone, as after moving to a new one. No backup is written until you set a passphrase again, or turn this off.'**
  String get backupLockMissing;

  /// Button: encrypt the backups.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get backupLockTurnOn;

  /// Button: stop encrypting the backups.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get backupLockTurnOff;

  /// Button: choose another passphrase for new backups.
  ///
  /// In en, this message translates to:
  /// **'Change passphrase'**
  String get backupLockChange;

  /// In the dialog that asks for a new passphrase for the backups.
  ///
  /// In en, this message translates to:
  /// **'You need the passphrase to restore on another phone, or after installing the app again. Nobody can recover it: write it down somewhere safe. A few words are easy to remember and hard to guess.\n\nIt protects the backup files, not the data inside the app. The CSV, zip and PDF files you export stay readable.'**
  String get backupLockNewBody;

  /// Added to the dialog when the passphrase is changed.
  ///
  /// In en, this message translates to:
  /// **'The backups made so far still need the old passphrase.'**
  String get backupLockChangeBody;

  /// Asks before encryption is turned off.
  ///
  /// In en, this message translates to:
  /// **'New backups will be readable by other apps again. The encrypted ones stay, and still need the passphrase.'**
  String get backupLockOffConfirm;

  /// Message after encryption was turned on.
  ///
  /// In en, this message translates to:
  /// **'Backups are encrypted. The first one is written and checked.'**
  String get backupLockDone;

  /// Dialog after encryption was turned on: earlier backups can still be read by anyone.
  ///
  /// In en, this message translates to:
  /// **'Delete the readable copies?'**
  String get backupPlainTitle;

  /// In that dialog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 earlier file can still be read without the passphrase.} other{{count} earlier files can still be read without the passphrase.}} The encrypted backup has just been written and checked.\n\nFiles you exported yourself, and the copies made before a restore, stay in Download/PlateLog: delete them in the Files app if you don’t want them.'**
  String backupPlainBody(int count);

  /// Button: leave the readable copies.
  ///
  /// In en, this message translates to:
  /// **'Keep them'**
  String get backupPlainKeep;

  /// Message when some readable copies could not be deleted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file couldn’t be deleted.} other{{count} files couldn’t be deleted.}}'**
  String backupPlainLeft(int count);

  /// Label of the field.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get passphraseField;

  /// Label of the second field, to type it again.
  ///
  /// In en, this message translates to:
  /// **'Once more'**
  String get passphraseAgain;

  /// Tooltip: show what is typed.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get passphraseShow;

  /// Tooltip: hide what is typed.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get passphraseHide;

  /// Error under the field.
  ///
  /// In en, this message translates to:
  /// **'At least {count} characters.'**
  String passphraseShort(int count);

  /// Error under the second field.
  ///
  /// In en, this message translates to:
  /// **'The two aren’t the same.'**
  String get passphraseDiffers;

  /// While the key is made from the passphrase.
  ///
  /// In en, this message translates to:
  /// **'This takes a few seconds, on purpose: it slows down anyone who tries to guess.'**
  String get passphraseWorking;

  /// While an archive of photos is made or opened.
  ///
  /// In en, this message translates to:
  /// **'This can take a minute with many photos. Keep the app open.'**
  String get passphraseWorkingLong;

  /// Button that sets a new passphrase.
  ///
  /// In en, this message translates to:
  /// **'Encrypt'**
  String get passphraseEncrypt;

  /// Button that opens an encrypted file.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get passphraseOpen;

  /// Dialog that asks for the passphrase of a file.
  ///
  /// In en, this message translates to:
  /// **'This file is encrypted'**
  String get passphraseAskTitle;

  /// In that dialog.
  ///
  /// In en, this message translates to:
  /// **'Type the passphrase it was made with.'**
  String get passphraseAskBody;

  /// Error: a wrong passphrase and a damaged file look the same.
  ///
  /// In en, this message translates to:
  /// **'That doesn’t open it. If you are sure of the passphrase, the file is damaged.'**
  String get passphraseWrong;

  /// Error: something else went wrong.
  ///
  /// In en, this message translates to:
  /// **'That didn’t work: {error}'**
  String passphraseFailed(String error);

  /// Backups screen section title
  ///
  /// In en, this message translates to:
  /// **'Daily copies'**
  String get backupsDatedTitle;

  /// Backups screen, explains the retention
  ///
  /// In en, this message translates to:
  /// **'In Downloads/PlateLog/auto: one per day for the last 7 days with a backup, plus one per week for 8 weeks.'**
  String get backupsDatedBody;

  /// Backups screen, no dated copies
  ///
  /// In en, this message translates to:
  /// **'None yet. The first one is written after your next workout.'**
  String get backupsDatedEmpty;

  /// Restore error when a dated copy was deleted
  ///
  /// In en, this message translates to:
  /// **'This copy is no longer in Downloads/PlateLog/auto.'**
  String get backupsMissing;

  /// Settings > Backups: card that tries a restore without touching the data; also the title of its error dialog context
  ///
  /// In en, this message translates to:
  /// **'Test restore'**
  String get backupsTest;

  /// What the test restore does
  ///
  /// In en, this message translates to:
  /// **'Loads the newest copy into a separate database and checks it. Your data isn\'t touched.'**
  String get backupsTestBody;

  /// Button that starts the test restore
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get backupsTestButton;

  /// When a test restore last passed. time is e.g. "Today at 18:04"
  ///
  /// In en, this message translates to:
  /// **'Last passed: {time}'**
  String backupsTestLast(String time);

  /// SnackBar after a test restore that passed
  ///
  /// In en, this message translates to:
  /// **'Test passed: this copy can be restored.'**
  String get backupsTestPassed;

  /// Title of the dialog after a test restore that failed
  ///
  /// In en, this message translates to:
  /// **'Test restore failed'**
  String get backupsTestFailed;

  /// Backups screen: button that reverts the last restore or clear
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get backupsUndo;

  /// Backups screen card title
  ///
  /// In en, this message translates to:
  /// **'Undo the last restore'**
  String get backupsUndoRestore;

  /// Backups screen card title, after Clear all data
  ///
  /// In en, this message translates to:
  /// **'Undo “Clear All Data”'**
  String get backupsUndoClear;

  /// Backups screen undo card title after merging two exercises
  ///
  /// In en, this message translates to:
  /// **'Undo the last exercise merge'**
  String get backupsUndoMerge;

  /// Backups screen undo card title after "Reset what the coach learned"
  ///
  /// In en, this message translates to:
  /// **'Undo the coach reset'**
  String get backupsUndoCoachReset;

  /// Backups screen undo card subtitle; time is like "Today at 18:04"
  ///
  /// In en, this message translates to:
  /// **'Puts back your data as it was before {time}. Available for 7 days.'**
  String backupsUndoBody(String time);

  /// Backups screen undo confirmation
  ///
  /// In en, this message translates to:
  /// **'Everything in the app now is replaced by the data from before.'**
  String get backupsUndoConfirm;

  /// Undo confirmation: finished workouts logged after the restore or clear.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The workout logged since then goes too.} other{The {count} workouts logged since then go too.}}'**
  String backupsUndoDropsWorkouts(int count);

  /// Snackbar after Undo
  ///
  /// In en, this message translates to:
  /// **'Your earlier data is back.'**
  String get backupsUndone;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Export Data'**
  String get settingsExportData;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Export your workout data'**
  String get settingsExportDataBody;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get settingsExport;

  /// Setting and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get settingsRestore;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'Replace all data with an \"Everything\" export, JSON, .zip or encrypted'**
  String get settingsRestoreBody;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get settingsRestoreButton;

  /// Setting, dialog title and confirm.
  ///
  /// In en, this message translates to:
  /// **'Clear All Data'**
  String get settingsClearAll;

  /// Setting subtitle.
  ///
  /// In en, this message translates to:
  /// **'All workout data, with 7 days to undo'**
  String get settingsClearAllBody;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Data Storage Info'**
  String get settingsDataInfoTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Your workout data is stored locally on your device using SQLite. This means your data is private and doesn\'t require an internet connection. However, it\'s recommended to export your data regularly as a backup.'**
  String get settingsDataInfoBody;

  /// Backup time.
  ///
  /// In en, this message translates to:
  /// **'Today at {clock}'**
  String settingsTimeToday(String clock);

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Bar weight'**
  String get settingsBarWeight;

  /// Field help.
  ///
  /// In en, this message translates to:
  /// **'An Olympic bar is 20 kg / 45 lbs'**
  String get settingsBarWeightHelp;

  /// Save button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Export Completed'**
  String get settingsExportDone;

  /// Export dialog body.
  ///
  /// In en, this message translates to:
  /// **'Exported {what} to:\n{location}'**
  String settingsExportedTo(String what, String location);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String settingsExportFailed(String error);

  /// File picker title.
  ///
  /// In en, this message translates to:
  /// **'Choose a PlateLog backup'**
  String get settingsChooseBackup;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'Could not read the file: {error}'**
  String settingsReadFailed(String error);

  /// Restore dialog.
  ///
  /// In en, this message translates to:
  /// **'Backup from {time}.'**
  String settingsBackupFrom(String time);

  /// Restore dialog: what the backup holds.
  ///
  /// In en, this message translates to:
  /// **'{workouts, plural, =1{1 workout} other{{workouts} workouts}} · {sets, plural, =1{1 set} other{{sets} sets}} · {weights, plural, =1{1 weight entry} other{{weights} weight entries}}'**
  String settingsBackupSummary(int workouts, int sets, int weights);

  /// Restore dialog.
  ///
  /// In en, this message translates to:
  /// **'This replaces everything currently in the app, settings included. A copy of your current data is saved to Downloads/PlateLog first.'**
  String get settingsRestoreWarning;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'Could not save a copy of your current data, so nothing was restored: {error}'**
  String settingsSafetyCopyFailed(String error);

  /// Restore refused because the trial restore failed. error is a full sentence
  ///
  /// In en, this message translates to:
  /// **'The backup didn\'t pass a test restore, so nothing was restored and your data is as it was. {error}'**
  String settingsTrialFailed(String error);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Backup restored. Previous data saved to {path}'**
  String settingsRestored(String path);

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The restore failed and your data was left as it was: {error}'**
  String settingsRestoreFailedBody(String error);

  /// Why a restore, clear, merge, coach reset or undo did not start; completes a "… failed: " message.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space on the phone: {needed} MB needed, {free} MB free.'**
  String storageFull(int needed, int free);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Restore failed'**
  String get settingsRestoreFailed;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Delete all your workout data? A copy is kept first: Settings → Backups can undo this for 7 days.'**
  String get settingsClearAllConfirm;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'All data cleared successfully'**
  String get settingsCleared;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear data: {error}'**
  String settingsClearFailed(String error);

  /// Reminder summary.
  ///
  /// In en, this message translates to:
  /// **'{days} at {time}'**
  String settingsReminderAt(String days, String time);

  /// Switch state.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// Reminder time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get settingsTime;

  /// Reminder days.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get settingsEveryDay;

  /// Colour row.
  ///
  /// In en, this message translates to:
  /// **'{hex} · default'**
  String settingsColourDefault(String hex);

  /// Opens the muscle map.
  ///
  /// In en, this message translates to:
  /// **'Muscle map'**
  String get exercisesMuscleMap;

  /// Search field hint.
  ///
  /// In en, this message translates to:
  /// **'Search exercises...'**
  String get exercisesSearchHint;

  /// Category filter chip: no filter.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get exercisesFilterAll;

  /// Empty list title.
  ///
  /// In en, this message translates to:
  /// **'No exercises found'**
  String get exercisesNoneFound;

  /// Empty list with a search/filter.
  ///
  /// In en, this message translates to:
  /// **'Try adjusting your search or filters'**
  String get exercisesNoneFoundFiltered;

  /// Empty library.
  ///
  /// In en, this message translates to:
  /// **'Add your first exercise to get started'**
  String get exercisesNoneYet;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get exercisesClearFilters;

  /// Star tooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get exercisesUnfavorite;

  /// Star tooltip.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get exercisesFavorite;

  /// Overflow menu tooltip.
  ///
  /// In en, this message translates to:
  /// **'Exercise options'**
  String get exercisesOptions;

  /// FAB.
  ///
  /// In en, this message translates to:
  /// **'Add Exercise'**
  String get exercisesAdd;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete Exercise'**
  String get exercisesDeleteTitle;

  /// Delete dialog.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this exercise? This action cannot be undone.'**
  String get exercisesDeleteBody;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the exercise: {error}'**
  String exercisesDeleteFailed(String error);

  /// Progress tab: shown instead of the charts when reading the sets failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load progress for this exercise.'**
  String get progressExerciseLoadError;

  /// Progress tab: shown instead of the chart when reading the weigh-ins failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load body weight history.'**
  String get progressWeightLoadError;

  /// Dialog title when deleting an exercise that has sets
  ///
  /// In en, this message translates to:
  /// **'Archive {name}?'**
  String exercisesArchiveTitle(String name);

  /// Archive dialog body
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its set stays} other{Its {count} sets stay}} in your history, records and charts. It leaves the library, the exercise pickers and the Coach. You can bring it back from the Archived filter.'**
  String exercisesArchiveBody(int count);

  /// Archive dialog button
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get exercisesArchive;

  /// Snackbar after archiving an exercise
  ///
  /// In en, this message translates to:
  /// **'{name} archived'**
  String exercisesArchived(String name);

  /// Exercises screen filter chip showing archived exercises
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get exercisesFilterArchived;

  /// Exercise menu item for an archived exercise
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get exercisesUnarchive;

  /// Empty state of the Archived filter
  ///
  /// In en, this message translates to:
  /// **'No archived exercises. Deleting an exercise that has sets archives it.'**
  String get exercisesNoneArchived;

  /// Exercise menu item: move this exercise’s history into another one
  ///
  /// In en, this message translates to:
  /// **'Merge into…'**
  String get exercisesMergeInto;

  /// Title of the picker for the merge target
  ///
  /// In en, this message translates to:
  /// **'Merge {name} into'**
  String exercisesMergeIntoTitle(String name);

  /// Merge confirmation title
  ///
  /// In en, this message translates to:
  /// **'Merge {source} into {target}?'**
  String exercisesMergeConfirmTitle(String source, String target);

  /// Merge confirmation, first sentence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{It has no sets.} =1{Its set moves over, and records are worked out again.} other{Its {count} sets move over, and records are worked out again.}}'**
  String exercisesMergeMoves(int count);

  /// Merge confirmation
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 template is updated.} other{{count} templates are updated.}}'**
  String exercisesMergeTemplates(int count);

  /// Merge confirmation
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 coach rating moves too.} other{{count} coach ratings move too.}}'**
  String exercisesMergeRatings(int count);

  /// Merge confirmation, when the two exercises have different load types. The fields are the lower-cased set-form labels (weight, added weight, assistance)
  ///
  /// In en, this message translates to:
  /// **'Careful: {source} is “{sourceType}” and {target} is “{targetType}”. The sets keep their numbers, so a logged {sourceField} will count as {targetField}.'**
  String exercisesMergeLoadTypes(
    String source,
    String target,
    String sourceType,
    String targetType,
    String sourceField,
    String targetField,
  );

  /// Merge confirmation, last sentence
  ///
  /// In en, this message translates to:
  /// **'{name} is then deleted. Settings → Backups can undo this for 7 days.'**
  String exercisesMergeEnd(String name);

  /// Merge confirmation button
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get exercisesMerge;

  /// Snackbar after a merge
  ///
  /// In en, this message translates to:
  /// **'{source} merged into {target}'**
  String exercisesMerged(String source, String target);

  /// Snackbar when a merge fails
  ///
  /// In en, this message translates to:
  /// **'Merge failed, nothing was changed: {error}'**
  String exercisesMergeFailed(String error);

  /// Screen title.
  ///
  /// In en, this message translates to:
  /// **'Exercise Categories'**
  String get categoriesTitle;

  /// Exercises in a category.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exercise} other{{count} exercises}}'**
  String categoriesExerciseCount(int count);

  /// Archived exercises in a category, after the exercise count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 archived} other{{count} archived}}'**
  String categoriesArchivedCount(int count);

  /// Overflow menu tooltip.
  ///
  /// In en, this message translates to:
  /// **'Category options'**
  String get categoriesOptions;

  /// FAB and dialog title.
  ///
  /// In en, this message translates to:
  /// **'New Category'**
  String get categoriesNew;

  /// Save error.
  ///
  /// In en, this message translates to:
  /// **'A category named \"{name}\" already exists.'**
  String categoriesExists(String name);

  /// Save error.
  ///
  /// In en, this message translates to:
  /// **'Could not save the category: {error}'**
  String categoriesSaveError(String error);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete Category'**
  String get categoriesDeleteTitle;

  /// Delete dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String categoriesDeleteBody(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Deleted \"{name}\"'**
  String categoriesDeleted(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the category: {error}'**
  String categoriesDeleteError(String error);

  /// Reassign dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"'**
  String categoriesDeleteNamed(String name);

  /// Reassign dialog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exercise still uses this category. Move it to:} other{{count} exercises still use this category. Move them to:}}'**
  String categoriesMoveExercises(int count);

  /// Reassign dialog: how many of the exercises are archived.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{That includes 1 archived exercise, so its history keeps a category.} other{That includes {count} archived exercises, so their history keeps a category.}}'**
  String categoriesMoveArchived(int count);

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No categories'**
  String get categoriesNone;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Add one to start grouping your exercises.'**
  String get categoriesNoneBody;

  /// Colour picker title.
  ///
  /// In en, this message translates to:
  /// **'Category colour'**
  String get categoriesColourTitle;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Edit Category'**
  String get categoriesEdit;

  /// Required field label.
  ///
  /// In en, this message translates to:
  /// **'Name *'**
  String get categoriesNameLabel;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get categoriesNameRequired;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get categoriesDescription;

  /// Field hint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Chest, Shoulders, Triceps'**
  String get categoriesDescriptionHint;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get categoriesColour;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Exercise updated successfully'**
  String get exerciseFormUpdated;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Edit Exercise'**
  String get exerciseFormEdit;

  /// Required field.
  ///
  /// In en, this message translates to:
  /// **'Exercise Name *'**
  String get exerciseFormName;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Please enter an exercise name'**
  String get exerciseFormNameRequired;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" already exists'**
  String exerciseFormNameExists(String name);

  /// Name validator when the name belongs to an archived exercise
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is archived: unarchive it from Exercises → Archived'**
  String exerciseFormNameArchived(String name);

  /// Dialog when a new exercise name belongs to an archived exercise
  ///
  /// In en, this message translates to:
  /// **'“{name}” is archived'**
  String exerciseArchivedTitle(String name);

  /// Body of the archived-name dialog
  ///
  /// In en, this message translates to:
  /// **'It kept its name and its history. Unarchive it to use it again, with all its past sets.'**
  String get exerciseArchivedBody;

  /// Snackbar after unarchiving from the archived-name dialog
  ///
  /// In en, this message translates to:
  /// **'{name} is back in the library'**
  String exerciseUnarchived(String name);

  /// Required field.
  ///
  /// In en, this message translates to:
  /// **'Category *'**
  String get exerciseFormCategory;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Please select a category'**
  String get exerciseFormCategoryRequired;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Instructions/Notes'**
  String get exerciseFormNotes;

  /// Section.
  ///
  /// In en, this message translates to:
  /// **'Exercise Type'**
  String get exerciseFormType;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Weight-based'**
  String get exerciseFormWeightBased;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Track weight lifted'**
  String get exerciseFormWeightBasedBody;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Time-based'**
  String get exerciseFormTimeBased;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Track duration'**
  String get exerciseFormTimeBasedBody;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Reps-based'**
  String get exerciseFormRepsBased;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Track repetitions'**
  String get exerciseFormRepsBasedBody;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Loaded with plates'**
  String get exerciseFormPlates;

  /// Switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the plate calculator'**
  String get exerciseFormPlatesBody;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Bar weight'**
  String get exerciseFormBarWeight;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to use the default bar'**
  String get exerciseFormBarWeightHelp;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive weight, or leave empty'**
  String get exerciseFormBarWeightInvalid;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get exerciseFormSaveChanges;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Enable at least one of Weight-based, Time-based or Reps-based'**
  String get exerciseFormTypeRequired;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Exercise added successfully'**
  String get exerciseFormAdded;

  /// Generic error with detail.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String commonErrorDetail(String error);

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No Templates Yet'**
  String get templatesNone;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Create a template to quickly start a routine workout'**
  String get templatesNoneBody;

  /// FAB and editor title.
  ///
  /// In en, this message translates to:
  /// **'New Template'**
  String get templatesNew;

  /// Play button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Start workout'**
  String get templatesStart;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete template'**
  String get templatesDelete;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Finish or cancel your active workout before starting a template'**
  String get templatesActiveWorkout;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete Template'**
  String get templatesDeleteTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String templatesDeleteBody(String name);

  /// Picker title.
  ///
  /// In en, this message translates to:
  /// **'Add Exercise to Template'**
  String get templateAddExercise;

  /// Picker title.
  ///
  /// In en, this message translates to:
  /// **'Add Superset to Template'**
  String get templateAddSuperset;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Please enter a template name'**
  String get templateNameRequired;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Add at least one exercise'**
  String get templateExerciseRequired;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save template: {error}'**
  String templateSaveError(String error);

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Template Name'**
  String get templateName;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Category (optional)'**
  String get templateCategory;

  /// No category.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get templateCategoryNone;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get templateNotes;

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No exercises added yet'**
  String get templateNoExercises;

  /// Missing exercise.
  ///
  /// In en, this message translates to:
  /// **'Unknown Exercise'**
  String get templateUnknownExercise;

  /// Menu item.
  ///
  /// In en, this message translates to:
  /// **'Remove from template'**
  String get templateRemoveExercise;

  /// Template editor title when editing an existing template, and the menu item that opens it.
  ///
  /// In en, this message translates to:
  /// **'Edit template'**
  String get templatesEdit;

  /// Template card menu item: saves a copy of the template.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get templatesDuplicate;

  /// Name given to a duplicated template.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String templatesCopyName(String name);

  /// Snackbar after duplicating a template.
  ///
  /// In en, this message translates to:
  /// **'Saved as \"{name}\"'**
  String templatesCopied(String name);

  /// Tooltip of the template card overflow menu.
  ///
  /// In en, this message translates to:
  /// **'Template options'**
  String get templatesOptions;

  /// Templates screen switch: the Coach tab suggests the templates in list order.
  ///
  /// In en, this message translates to:
  /// **'Rotation'**
  String get templatesRotation;

  /// Subtitle of the rotation switch.
  ///
  /// In en, this message translates to:
  /// **'The Coach tab suggests these in order, one after the other. Long-press and drag to reorder.'**
  String get templatesRotationBody;

  /// Workout details action and dialog title: saves this workout as a template.
  ///
  /// In en, this message translates to:
  /// **'Save as template'**
  String get detailSaveAsTemplate;

  /// Snackbar after saving a workout as a template.
  ///
  /// In en, this message translates to:
  /// **'Saved as template \"{name}\"'**
  String templateSavedAs(String name);

  /// Snackbar when a workout with no sets is saved as a template.
  ///
  /// In en, this message translates to:
  /// **'This workout has no exercises to save'**
  String get templateNothingToSave;

  /// Checkbox in the finish-workout dialog.
  ///
  /// In en, this message translates to:
  /// **'Also save as a template'**
  String get workoutCompleteSaveTemplate;

  /// Planned working sets of a template exercise, in the template editor.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set} other{{count} sets}}'**
  String templateSetCount(int count);

  /// Template editor: the exercise has no planned set count.
  ///
  /// In en, this message translates to:
  /// **'No set count'**
  String get templateSetCountNone;

  /// Tooltip: lowers the planned set count.
  ///
  /// In en, this message translates to:
  /// **'Fewer sets'**
  String get templateFewerSets;

  /// Tooltip: raises the planned set count.
  ///
  /// In en, this message translates to:
  /// **'More sets'**
  String get templateMoreSets;

  /// Workout exercise card chip: working sets done of the template's planned sets.
  ///
  /// In en, this message translates to:
  /// **'{done} of {planned, plural, =1{1 set} other{{planned} sets}}'**
  String setsPlannedProgress(int done, int planned);

  /// Coach reason: the template's planned sets are done.
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, =1{That was the set your template plans} other{That makes the {sets} sets your template plans}}; one more is optional.'**
  String coachSetsDoneTemplateWhy(int sets);

  /// Why sheet line: the template's planned sets for the lift.
  ///
  /// In en, this message translates to:
  /// **'Your template plans {sets, plural, =1{1 working set} other{{sets} working sets}} on this lift.'**
  String coachTemplateSets(int sets);

  /// Picker title.
  ///
  /// In en, this message translates to:
  /// **'Select Exercise'**
  String get pickerSelectExercise;

  /// Multi-select picker title.
  ///
  /// In en, this message translates to:
  /// **'Select Exercises'**
  String get pickerSelectExercises;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" added to selection.'**
  String pickerAddedToSelection(String name);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" is already added.'**
  String pickerAlreadyAdded(String name);

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Search exercises'**
  String get pickerSearch;

  /// Create an exercise with the searched name.
  ///
  /// In en, this message translates to:
  /// **'Create \"{name}\"'**
  String pickerCreateNamed(String name);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Create new exercise'**
  String get pickerCreateNew;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No exercises available yet'**
  String get pickerNoneYet;

  /// Empty-state button.
  ///
  /// In en, this message translates to:
  /// **'Create first exercise'**
  String get pickerCreateFirst;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No exercises match your search'**
  String get pickerNoMatch;

  /// Multi-select confirm.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Add 1 Exercise} other{Add {count} Exercises}}'**
  String pickerAddCount(int count);

  /// Multi-select confirm, disabled.
  ///
  /// In en, this message translates to:
  /// **'Select at least {count}'**
  String pickerSelectAtLeast(int count);

  /// Progress date range.
  ///
  /// In en, this message translates to:
  /// **'Last 30 Days'**
  String get rangeLast30;

  /// Progress date range.
  ///
  /// In en, this message translates to:
  /// **'Last 90 Days'**
  String get rangeLast90;

  /// Progress date range.
  ///
  /// In en, this message translates to:
  /// **'Last 6 Months'**
  String get rangeLast6Months;

  /// Progress date range.
  ///
  /// In en, this message translates to:
  /// **'Last Year'**
  String get rangeLastYear;

  /// Progress date range.
  ///
  /// In en, this message translates to:
  /// **'All Time'**
  String get rangeAll;

  /// Date range chip, max 4 characters.
  ///
  /// In en, this message translates to:
  /// **'30d'**
  String get rangeLast30Short;

  /// Date range chip, max 4 characters.
  ///
  /// In en, this message translates to:
  /// **'90d'**
  String get rangeLast90Short;

  /// Date range chip, max 4 characters.
  ///
  /// In en, this message translates to:
  /// **'6m'**
  String get rangeLast6MonthsShort;

  /// Date range chip, max 4 characters.
  ///
  /// In en, this message translates to:
  /// **'1y'**
  String get rangeLastYearShort;

  /// Date range chip, max 4 characters (but 5 fits).
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get rangeAllShort;

  /// Chart metric.
  ///
  /// In en, this message translates to:
  /// **'Top set'**
  String get metricTopSet;

  /// Chart metric.
  ///
  /// In en, this message translates to:
  /// **'Est. 1RM'**
  String get metricE1rm;

  /// Chart metric.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get metricVolume;

  /// Chart metric.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get metricReps;

  /// Chart metric description.
  ///
  /// In en, this message translates to:
  /// **'Heaviest weight lifted that session'**
  String get metricTopSetBody;

  /// Chart metric description.
  ///
  /// In en, this message translates to:
  /// **'Epley estimate from the best set'**
  String get metricE1rmBody;

  /// Chart metric description.
  ///
  /// In en, this message translates to:
  /// **'Weight x reps, warm-ups excluded'**
  String get metricVolumeBody;

  /// Chart metric description.
  ///
  /// In en, this message translates to:
  /// **'Total working reps that session'**
  String get metricRepsBody;

  /// Chart style.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get chartLine;

  /// Chart style.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get chartBars;

  /// Rep range band.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get bandStrength;

  /// Rep range band.
  ///
  /// In en, this message translates to:
  /// **'Hypertrophy'**
  String get bandHypertrophy;

  /// Rep range band.
  ///
  /// In en, this message translates to:
  /// **'Endurance'**
  String get bandEndurance;

  /// Rep range band's reps.
  ///
  /// In en, this message translates to:
  /// **'1–5 reps'**
  String get bandStrengthReps;

  /// Rep range band's reps.
  ///
  /// In en, this message translates to:
  /// **'6–12 reps'**
  String get bandHypertrophyReps;

  /// Rep range band's reps.
  ///
  /// In en, this message translates to:
  /// **'13+ reps'**
  String get bandEnduranceReps;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Waist'**
  String get measureWaist;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Chest'**
  String get measureChest;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Hips'**
  String get measureHips;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Neck'**
  String get measureNeck;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Left arm'**
  String get measureLeftArm;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Right arm'**
  String get measureRightArm;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Left thigh'**
  String get measureLeftThigh;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Right thigh'**
  String get measureRightThigh;

  /// Body measurement.
  ///
  /// In en, this message translates to:
  /// **'Calves'**
  String get measureCalves;

  /// Body measurement (percentage).
  ///
  /// In en, this message translates to:
  /// **'Body fat'**
  String get measureBodyFat;

  /// Home section name (Customise home).
  ///
  /// In en, this message translates to:
  /// **'Start / resume workout'**
  String get homeBlockWorkout;

  /// Home section name.
  ///
  /// In en, this message translates to:
  /// **'Welcome card'**
  String get homeBlockWelcome;

  /// Home section name.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get homeBlockQuickActions;

  /// Home section name.
  ///
  /// In en, this message translates to:
  /// **'Consistency & achievements'**
  String get homeBlockHeatmap;

  /// Home section name.
  ///
  /// In en, this message translates to:
  /// **'Recent workouts'**
  String get homeBlockRecent;

  /// Home section name.
  ///
  /// In en, this message translates to:
  /// **'Weight goal'**
  String get homeBlockWeightGoal;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get progressTabAnalytics;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Body Weight'**
  String get progressTabBodyWeight;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get progressTabHistory;

  /// Exercise selector.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose an exercise'**
  String get progressTapToChoose;

  /// Weight trend.
  ///
  /// In en, this message translates to:
  /// **'{weight} decreasing'**
  String progressTrendDown(String weight);

  /// Weight trend.
  ///
  /// In en, this message translates to:
  /// **'{weight} stable'**
  String progressTrendStable(String weight);

  /// Expands the recent entries list.
  ///
  /// In en, this message translates to:
  /// **'Show {count} more'**
  String progressShowMore(int count);

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get progressTabExercise;

  /// Date range menu tooltip.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get progressDateRange;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Rep maxes'**
  String get progressRepMaxes;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Heaviest weight for at least that many reps, all-time'**
  String get progressRepMaxesBody;

  /// A number of reps.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rep} other{{count} reps}}'**
  String commonRepCount(int count);

  /// Exercise selector, empty library.
  ///
  /// In en, this message translates to:
  /// **'No exercises yet'**
  String get progressNoExercises;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'Select an Exercise'**
  String get progressSelectTitle;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Choose an exercise from the dropdown above to view your progress'**
  String get progressSelectBody;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'No Progress Data'**
  String get progressNoData;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Complete some workouts with this exercise to see your progress'**
  String get progressNoDataBody;

  /// Stat label (all caps).
  ///
  /// In en, this message translates to:
  /// **'MAX WEIGHT'**
  String get progressMaxWeight;

  /// All-time best weight.
  ///
  /// In en, this message translates to:
  /// **'All-time: {weight}'**
  String progressAllTime(String weight);

  /// Stat label (all caps).
  ///
  /// In en, this message translates to:
  /// **'TOTAL VOLUME'**
  String get progressTotalVolume;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Recent Sessions'**
  String get progressRecentSessions;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'That workout is no longer available.'**
  String get progressWorkoutGone;

  /// Empty chart; metric name in lower case.
  ///
  /// In en, this message translates to:
  /// **'No {metric} data for this exercise yet.'**
  String progressNoMetricData(String metric);

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'No Weight Data'**
  String get progressNoWeight;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Start logging your weight to track your progress'**
  String get progressNoWeightBody;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Weight Trend'**
  String get progressWeightTrend;

  /// Weight trend.
  ///
  /// In en, this message translates to:
  /// **'{weight} increasing'**
  String progressTrendUp(String weight);

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Weight History'**
  String get progressWeightHistory;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Recent Entries'**
  String get progressRecentEntries;

  /// Chart line for the target weight.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get progressGoalLine;

  /// Chart metric selector.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get progressMetric;

  /// Achievement prefix (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'Milestone · '**
  String get achievementMilestone;

  /// Weekly goal progress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {goal, plural, =1{1 workout} other{{goal} workouts}}'**
  String heatmapWeekProgress(int done, int goal);

  /// Weekly goal met.
  ///
  /// In en, this message translates to:
  /// **'Goal reached — anything else is a bonus.'**
  String get heatmapGoalReached;

  /// Weekly goal not met yet; days left, today included.
  ///
  /// In en, this message translates to:
  /// **'Resets Monday · {days, plural, =1{1 day left} other{{days} days left}}'**
  String heatmapResets(int days);

  /// Achievement prefix (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'New best · '**
  String get achievementNewBest;

  /// Milestone title (always 10 or more).
  ///
  /// In en, this message translates to:
  /// **'{count} workouts'**
  String achievementWorkouts(int count);

  /// Milestone detail.
  ///
  /// In en, this message translates to:
  /// **'logged since you started'**
  String get achievementWorkoutsDetail;

  /// Relative date, lower case.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get relativeToday;

  /// Relative date, lower case.
  ///
  /// In en, this message translates to:
  /// **'yesterday'**
  String get relativeYesterday;

  /// Relative date, compact.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String relativeDaysAgo(int days);

  /// Relative date, compact.
  ///
  /// In en, this message translates to:
  /// **'{weeks}w ago'**
  String relativeWeeksAgo(int weeks);

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Repeat workout'**
  String get detailRepeat;

  /// Dialog body, unnamed workout.
  ///
  /// In en, this message translates to:
  /// **'You already have a workout in progress. Finish or cancel it before starting a repeat of this workout.'**
  String get detailAlreadyActiveBody;

  /// Dialog body, unnamed workout.
  ///
  /// In en, this message translates to:
  /// **'Start a new workout with the same exercises as this workout?'**
  String get detailRepeatBody;

  /// Title of an unnamed workout's details.
  ///
  /// In en, this message translates to:
  /// **'Workout Details'**
  String get detailTitle;

  /// Tooltip of the Workout Details menu
  ///
  /// In en, this message translates to:
  /// **'Workout options'**
  String get detailOptions;

  /// Workout Details menu item and dialog title
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get detailRename;

  /// Workout Details menu item
  ///
  /// In en, this message translates to:
  /// **'Change date and time'**
  String get detailChangeDate;

  /// Workout Details menu item and duration sheet title
  ///
  /// In en, this message translates to:
  /// **'Change duration'**
  String get detailChangeDuration;

  /// Hours field label in the change duration sheet
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get detailDurationHours;

  /// Minutes field label in the change duration sheet
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get detailDurationMinutes;

  /// Helper text in the change duration sheet showing the allowed range
  ///
  /// In en, this message translates to:
  /// **'Between 1 minute and 24 hours.'**
  String get detailDurationHint;

  /// Validation error when the chosen workout duration is under 1 minute or over 24 hours
  ///
  /// In en, this message translates to:
  /// **'Enter a duration between 1 minute and 24 hours.'**
  String get detailDurationRangeError;

  /// Validation error when workout start plus chosen duration would be after now
  ///
  /// In en, this message translates to:
  /// **'With that duration the workout would end in the future. Move the start time earlier first.'**
  String get detailDurationEndsInFuture;

  /// Non-blocking warning in the change duration sheet when logged sets span longer than the chosen duration
  ///
  /// In en, this message translates to:
  /// **'Your logged sets span {span}. You can still save this duration.'**
  String detailDurationShorterThanSets(String span);

  /// Snackbar after deleting a set from a past workout
  ///
  /// In en, this message translates to:
  /// **'Set deleted'**
  String get detailSetDeleted;

  /// Dialog title when deleting the only remaining set of a past workout
  ///
  /// In en, this message translates to:
  /// **'Delete this workout?'**
  String get detailDeleteLastSetTitle;

  /// Dialog body offering to delete the workout instead of leaving it empty
  ///
  /// In en, this message translates to:
  /// **'This is the only set in this workout. Delete the workout instead?'**
  String get detailDeleteLastSetBody;

  /// Workout Details menu item and dialog title
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get detailEditNotes;

  /// Workout Details menu item
  ///
  /// In en, this message translates to:
  /// **'Delete workout'**
  String get detailDelete;

  /// Delete confirmation title
  ///
  /// In en, this message translates to:
  /// **'Delete this workout?'**
  String get detailDeleteTitle;

  /// Delete confirmation body
  ///
  /// In en, this message translates to:
  /// **'{sets, plural, =0{It has no sets} =1{Its set is deleted too} other{Its {sets} sets are deleted too}}{records, plural, =0{.} =1{, including 1 record. Later sets may become records instead.} other{, including {records} records. Later sets may become records instead.}}'**
  String detailDeleteBody(int sets, int records);

  /// Snackbar after deleting a workout
  ///
  /// In en, this message translates to:
  /// **'Workout deleted'**
  String get detailDeleted;

  /// Error when the chosen date and time are after now
  ///
  /// In en, this message translates to:
  /// **'A workout can’t be in the future.'**
  String get detailDateInFuture;

  /// Snackbar when a moved workout would end after now.
  ///
  /// In en, this message translates to:
  /// **'At that time the workout would end in the future. Pick an earlier start.'**
  String get detailDateEndsInFuture;

  /// Tooltip, disabled.
  ///
  /// In en, this message translates to:
  /// **'No exercises to repeat'**
  String get detailNothingToRepeat;

  /// Empty workout.
  ///
  /// In en, this message translates to:
  /// **'No exercises recorded'**
  String get detailNoExercises;

  /// Stat label.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get detailDate;

  /// Stat label.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get detailSets;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get detailNotes;

  /// Missing exercise.
  ///
  /// In en, this message translates to:
  /// **'Unknown Exercise (ID: {id})'**
  String detailUnknownExercise(int id);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not save the set: {error}'**
  String detailSaveSetError(String error);

  /// Date with time.
  ///
  /// In en, this message translates to:
  /// **'Today, {time}'**
  String dateTodayAt(String time);

  /// Date with time.
  ///
  /// In en, this message translates to:
  /// **'Yesterday, {time}'**
  String dateYesterdayAt(String time);

  /// A date and a time.
  ///
  /// In en, this message translates to:
  /// **'{date}, {time}'**
  String dateAt(String date, String time);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Workout Already in Progress'**
  String get detailAlreadyActive;

  /// Dialog body, named workout.
  ///
  /// In en, this message translates to:
  /// **'You already have \"{name}\" in progress. Finish or cancel it before starting a repeat of this workout.'**
  String detailAlreadyActiveNamed(String name);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Go to Active Workout'**
  String get detailGoToActive;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Repeat Workout'**
  String get detailRepeatTitle;

  /// Dialog body, named workout.
  ///
  /// In en, this message translates to:
  /// **'Start a new workout with the same exercises as \"{name}\"?'**
  String detailRepeatNamed(String name);

  /// Dialog note.
  ///
  /// In en, this message translates to:
  /// **'Sets are not copied — you start from an empty log.'**
  String get detailRepeatNote;

  /// Name of an exercise that no longer exists.
  ///
  /// In en, this message translates to:
  /// **'(deleted exercise)'**
  String get commonDeletedExercise;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Edit set {number}'**
  String editSetTitle(int number);

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No Workouts Yet'**
  String get historyNone;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Complete your first workout to see it here'**
  String get historyNoneBody;

  /// History search field hint
  ///
  /// In en, this message translates to:
  /// **'Search workouts, exercises, notes'**
  String get historySearchHint;

  /// Tooltip of the search clear button
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get historyClearSearch;

  /// History filter chip: only workouts with this exercise
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get historyFilterExercise;

  /// History filter chip
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get historyFilterCategory;

  /// Tooltip of the History date range filter
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get historyFilterDates;

  /// History filter chip: only workouts with a new best
  ///
  /// In en, this message translates to:
  /// **'With records'**
  String get historyFilterRecords;

  /// History month header, e.g. "December 2026 · 9 workouts"
  ///
  /// In en, this message translates to:
  /// **'{month} · {count, plural, =1{1 workout} other{{count} workouts}}'**
  String historyMonthHeader(String month, int count);

  /// History, nothing matches the search or filters
  ///
  /// In en, this message translates to:
  /// **'No workouts match'**
  String get historyNoMatches;

  /// History button: log a workout after the fact
  ///
  /// In en, this message translates to:
  /// **'Log a past workout'**
  String get historyLogPast;

  /// Snackbar when logging a past workout while one is running
  ///
  /// In en, this message translates to:
  /// **'Finish or cancel the workout in progress first.'**
  String get historyLogPastBusy;

  /// Workout volume.
  ///
  /// In en, this message translates to:
  /// **'{weight} total'**
  String historyVolumeTotal(String weight);

  /// Screen title.
  ///
  /// In en, this message translates to:
  /// **'Training Consistency'**
  String get heatmapTitle;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get heatmapLast12Months;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Recent achievements'**
  String get heatmapRecentAchievements;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Beat a previous best and it will show up here.'**
  String get heatmapNoAchievements;

  /// Delta tile.
  ///
  /// In en, this message translates to:
  /// **'{percent}% vs last week'**
  String analyticsVsLastWeek(int percent);

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Log a few workouts and a trend will appear here.'**
  String get analyticsTrendEmpty;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'By calendar month, over the selected range'**
  String get analyticsByMonth;

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Finish a full week of training to see your adherence here.'**
  String get analyticsConsistencyEmpty;

  /// Weeks on target.
  ///
  /// In en, this message translates to:
  /// **'{met} of {weeks} weeks · {percent}%'**
  String analyticsWeeksMet(int met, int weeks, int percent);

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Log some weighted sets and this fills in.'**
  String get analyticsWeightedEmpty;

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Tag exercises with muscle groups to see this.'**
  String get analyticsBalanceEmpty;

  /// Balance summary.
  ///
  /// In en, this message translates to:
  /// **'Under-trained: {groups}'**
  String analyticsUnderTrained(String groups);

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Log some sets and this fills in.'**
  String get analyticsFocusEmpty;

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'No weighted sets in this range yet.'**
  String get analyticsVolumeSplitEmpty;

  /// Empty card.
  ///
  /// In en, this message translates to:
  /// **'Beat a previous best and it will be listed here.'**
  String get analyticsRecordsEmpty;

  /// Error state.
  ///
  /// In en, this message translates to:
  /// **'Could not load your analytics.'**
  String get analyticsLoadError;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'This week vs last'**
  String get analyticsWeekVsLast;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Monday to Sunday'**
  String get analyticsMondayToSunday;

  /// Stat label.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get analyticsWorkouts;

  /// Delta tile, nothing to compare.
  ///
  /// In en, this message translates to:
  /// **'no data last week'**
  String get analyticsNoDataLastWeek;

  /// Delta tile when only one of the two weeks was a deload week: last week's figure, no percentage.
  ///
  /// In en, this message translates to:
  /// **'last week: {value}'**
  String analyticsLastWeekValue(String value);

  /// Week-over-week note, shown instead of percentages.
  ///
  /// In en, this message translates to:
  /// **'Last week was a deload week, so it isn\'t a fair comparison.'**
  String get analyticsLastWeekWasDeload;

  /// Week-over-week note, shown instead of percentages.
  ///
  /// In en, this message translates to:
  /// **'This is a deload week: less than last week is the plan.'**
  String get analyticsThisWeekIsDeload;

  /// Note on the muscle-balance and rep-range cards.
  ///
  /// In en, this message translates to:
  /// **'Deload weeks aren\'t counted.'**
  String get analyticsDeloadLeftOut;

  /// Empty muscle-balance or rep-range card.
  ///
  /// In en, this message translates to:
  /// **'This range only has deload weeks, which aren\'t counted here.'**
  String get analyticsOnlyDeload;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Training trend'**
  String get analyticsTrend;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'By week, over the selected range'**
  String get analyticsByWeek;

  /// Granularity.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get analyticsWeek;

  /// Granularity.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get analyticsMonth;

  /// A number of workouts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workout} other{{count} workouts}}'**
  String analyticsWorkoutCount(int count);

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Consistency vs. goal'**
  String get analyticsConsistency;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Completed workouts per week against a goal of {goal}'**
  String analyticsConsistencyBody(int goal);

  /// Empty value.
  ///
  /// In en, this message translates to:
  /// **'No data yet'**
  String get analyticsNoData;

  /// Bar tooltip: workouts of the weekly goal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {goal}'**
  String analyticsOfGoal(int done, int goal);

  /// Streak chip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week on target} other{{count} weeks on target}}'**
  String analyticsStreak(int count);

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Volume by muscle group'**
  String get analyticsVolumeByGroup;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'A set counts toward every muscle it trains, so the segments add up to more than the session total.'**
  String get analyticsVolumeByGroupBody;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Muscle group balance'**
  String get analyticsBalance;

  /// Balance summary.
  ///
  /// In en, this message translates to:
  /// **'Looks balanced across your trained muscle groups.'**
  String get analyticsBalanced;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Sets per group against the average, over the selected range'**
  String get analyticsBalanceBody;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Training focus'**
  String get analyticsFocus;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Sets by rep range, over the selected range'**
  String get analyticsFocusBody;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Where your volume goes'**
  String get analyticsVolumeSplit;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'By exercise category, over the selected range'**
  String get analyticsVolumeSplitBody;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Personal records'**
  String get analyticsRecords;

  /// Collapse a list.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get analyticsShowLess;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error loading measurements: {error}'**
  String measureLoadError(String error);

  /// Button and dialog title.
  ///
  /// In en, this message translates to:
  /// **'Log measurements'**
  String get measureLog;

  /// Hint.
  ///
  /// In en, this message translates to:
  /// **'Lengths follow your weight unit: cm with kg, inches with lbs.'**
  String get measureUnitsHint;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Measurement saved} other{{count} measurements saved}}'**
  String measureSaved(int count);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error saving measurements: {error}'**
  String measureSaveError(String error);

  /// Change since the previous entry.
  ///
  /// In en, this message translates to:
  /// **'no change'**
  String get measureNoChange;

  /// Measurement row, empty.
  ///
  /// In en, this message translates to:
  /// **'No entries yet'**
  String get measureNoEntries;

  /// Dialog hint.
  ///
  /// In en, this message translates to:
  /// **'Fill in any you measured'**
  String get measureFillIn;

  /// Empty history.
  ///
  /// In en, this message translates to:
  /// **'No entries yet. Use \"Log measurements\" to add one.'**
  String get measureNoEntriesBody;

  /// Overflow tooltip.
  ///
  /// In en, this message translates to:
  /// **'Entry options'**
  String get measureEntryOptions;

  /// Dialog title; measurement name in lower case.
  ///
  /// In en, this message translates to:
  /// **'Edit {type}'**
  String measureEditTitle(String type);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid value'**
  String get measureInvalid;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error updating entry: {error}'**
  String measureUpdateError(String error);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete entry'**
  String get measureDeleteTitle;

  /// Dialog body; measurement name in lower case.
  ///
  /// In en, this message translates to:
  /// **'Delete the {type} entry from {date}?'**
  String measureDeleteBody(String type, String date);

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error deleting entry: {error}'**
  String measureDeleteError(String error);

  /// Body tracking tab.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weightTabWeight;

  /// Body tracking tab.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get weightTabMeasurements;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this weight entry?'**
  String get weightDeleteBody;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error loading weight entries: {error}'**
  String weightLoadError(String error);

  /// Screen title.
  ///
  /// In en, this message translates to:
  /// **'Body Tracking'**
  String get weightTitle;

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Log Your Weight'**
  String get weightLogTitle;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'No Weight Entries'**
  String get weightNone;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Add your first weight entry above'**
  String get weightNoneBody;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Please enter a weight value'**
  String get weightRequired;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid weight'**
  String get weightInvalid;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Weight entry added successfully'**
  String get weightAdded;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Error adding weight entry: {error}'**
  String weightAddError(String error);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Edit Weight Entry'**
  String get weightEditTitle;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Weight entry updated'**
  String get weightUpdated;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete Weight Entry'**
  String get weightDeleteTitle;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Weight entry deleted'**
  String get weightDeleted;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'Set a target to track progress towards it'**
  String get goalNoneBody;

  /// Weight left to the goal.
  ///
  /// In en, this message translates to:
  /// **'{weight} to lose'**
  String goalToLose(String weight);

  /// Weight left to the goal.
  ///
  /// In en, this message translates to:
  /// **'{weight} to gain'**
  String goalToGain(String weight);

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'No weight goal'**
  String get goalNone;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Set a target'**
  String get goalSet;

  /// Status.
  ///
  /// In en, this message translates to:
  /// **'Goal reached'**
  String get goalReached;

  /// Status.
  ///
  /// In en, this message translates to:
  /// **'Log a weight to see progress'**
  String get goalLogWeight;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get targetLabel;

  /// Field helper.
  ///
  /// In en, this message translates to:
  /// **'Progress is measured from your current weight'**
  String get targetHelp;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Rounded down to the nearest {step}'**
  String warmupRoundedStep(String step);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Log 1 warm-up set} other{Log {count} warm-up sets}}'**
  String warmupLogCount(int count);

  /// Muscle map, nothing drawable.
  ///
  /// In en, this message translates to:
  /// **'None of this exercise\'s muscle groups can be shown on the diagram.'**
  String get muscleMapNoneDrawable;

  /// Picker title and button.
  ///
  /// In en, this message translates to:
  /// **'Choose Exercise'**
  String get muscleMapChoose;

  /// Screen title / section.
  ///
  /// In en, this message translates to:
  /// **'Muscle Map'**
  String get muscleMapTitle;

  /// Change the exercise.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get muscleMapChange;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'See what an exercise works'**
  String get muscleMapEmpty;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Pick an exercise to highlight it on the muscle map.'**
  String get muscleMapEmptyBody;

  /// Details of a deleted exercise.
  ///
  /// In en, this message translates to:
  /// **'This exercise was deleted'**
  String get exerciseDeleted;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit exercise'**
  String get exerciseEditTooltip;

  /// Section.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get exerciseInstructions;

  /// Section.
  ///
  /// In en, this message translates to:
  /// **'Muscle Groups'**
  String get exerciseMuscleGroups;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Plate Calculator'**
  String get plateTitle;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Target weight'**
  String get plateTarget;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get plateBar;

  /// Section.
  ///
  /// In en, this message translates to:
  /// **'Per side'**
  String get platePerSide;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Enter a target weight'**
  String get plateEnterTarget;

  /// Result.
  ///
  /// In en, this message translates to:
  /// **'No plates needed'**
  String get plateNone;

  /// Plate calculator: the target weight is under the bar's own.
  ///
  /// In en, this message translates to:
  /// **'Lighter than the empty bar ({bar})'**
  String plateBelowBar(String bar);

  /// Plates can't make the exact weight.
  ///
  /// In en, this message translates to:
  /// **'Closest achievable: {achieved} ({missing} short)'**
  String plateClosest(String achieved, String missing);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Use this weight'**
  String get plateUse;

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Warm-up sets'**
  String get warmupTitle;

  /// Sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Rounded down to what your plates can load'**
  String get warmupRoundedPlates;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Working weight'**
  String get warmupWorking;

  /// Empty state.
  ///
  /// In en, this message translates to:
  /// **'Enter a working weight above the bar to see the ramp.'**
  String get warmupEmpty;

  /// Button, nothing to log.
  ///
  /// In en, this message translates to:
  /// **'Log warm-ups'**
  String get warmupLog;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Hex colour'**
  String get hexLabel;

  /// Validator.
  ///
  /// In en, this message translates to:
  /// **'Not a hex colour'**
  String get hexInvalid;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Use colour'**
  String get hexUse;

  /// Body view.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get diagramFront;

  /// Body view.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get diagramBack;

  /// Title of the page that sets what the workout screen shows, and its row in Settings.
  ///
  /// In en, this message translates to:
  /// **'Workout screen'**
  String get customiseWorkoutTitle;

  /// Subtitle of customiseWorkoutTitle in Settings.
  ///
  /// In en, this message translates to:
  /// **'Step buttons, last time, notes and what else shows while you train'**
  String get customiseWorkoutTile;

  /// Workout screen's menu: opens customiseWorkoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Customise this screen'**
  String get customiseWorkoutMenu;

  /// Help at the top of customiseWorkoutTitle.
  ///
  /// In en, this message translates to:
  /// **'What you switch off is only hidden: nothing you logged is lost.'**
  String get customiseWorkoutBody;

  /// Heading over the settings of the set form.
  ///
  /// In en, this message translates to:
  /// **'Adding a set'**
  String get customiseWorkoutForm;

  /// Heading over the settings of the rest of the workout screen.
  ///
  /// In en, this message translates to:
  /// **'On the screen'**
  String get customiseWorkoutScreen;

  /// Setting: which fields get step buttons.
  ///
  /// In en, this message translates to:
  /// **'− and + buttons'**
  String get settingStepButtons;

  /// Choice of settingStepButtons.
  ///
  /// In en, this message translates to:
  /// **'Weight and reps'**
  String get settingStepBoth;

  /// Choice of settingStepButtons.
  ///
  /// In en, this message translates to:
  /// **'Weight only'**
  String get settingStepWeight;

  /// Choice of settingStepButtons.
  ///
  /// In en, this message translates to:
  /// **'Reps only'**
  String get settingStepReps;

  /// Setting: how much one tap on − or + changes the weight.
  ///
  /// In en, this message translates to:
  /// **'Weight step'**
  String get settingWeightStep;

  /// Choice: the app works the value out.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get settingAutomatic;

  /// Under settingAutomatic, for settingWeightStep.
  ///
  /// In en, this message translates to:
  /// **'The step you usually take on each exercise'**
  String get settingWeightStepAuto;

  /// Setting: how much one tap on − or + changes the reps.
  ///
  /// In en, this message translates to:
  /// **'Reps step'**
  String get settingRepsStep;

  /// Setting: how much of the last session shows in the set form.
  ///
  /// In en, this message translates to:
  /// **'Last time, above the fields'**
  String get settingLastTime;

  /// Choice of settingLastTime.
  ///
  /// In en, this message translates to:
  /// **'Every set'**
  String get settingLastTimeSets;

  /// Choice of settingLastTime.
  ///
  /// In en, this message translates to:
  /// **'One line'**
  String get settingLastTimeLine;

  /// Setting: what the setSameAsLast chip copies.
  ///
  /// In en, this message translates to:
  /// **'“Same as last” button'**
  String get settingCopyLast;

  /// Choice of settingCopyLast.
  ///
  /// In en, this message translates to:
  /// **'Copies the weight'**
  String get settingCopyWeight;

  /// Choice of settingCopyLast.
  ///
  /// In en, this message translates to:
  /// **'Copies weight and reps'**
  String get settingCopyBoth;

  /// Choice for the note of a set.
  ///
  /// In en, this message translates to:
  /// **'Behind a button'**
  String get settingNoteChip;

  /// Choice for the note of a set.
  ///
  /// In en, this message translates to:
  /// **'Always open'**
  String get settingNoteOpen;

  /// Setting: the setWarmup chip in the set form.
  ///
  /// In en, this message translates to:
  /// **'Warm-up button'**
  String get settingWarmupButton;

  /// Setting: the button in the weight field.
  ///
  /// In en, this message translates to:
  /// **'Plate calculator button'**
  String get settingPlateCalculator;

  /// Under settingPlateCalculator.
  ///
  /// In en, this message translates to:
  /// **'On exercises loaded with plates'**
  String get settingPlateCalculatorBody;

  /// Setting: the oddSetTitle question.
  ///
  /// In en, this message translates to:
  /// **'Ask about unusual sets'**
  String get settingOddSet;

  /// Under settingOddSet.
  ///
  /// In en, this message translates to:
  /// **'When weight or reps are far over your best'**
  String get settingOddSetBody;

  /// Setting: the line in the workout screen's header.
  ///
  /// In en, this message translates to:
  /// **'Exercise and set count'**
  String get settingCounts;

  /// Setting.
  ///
  /// In en, this message translates to:
  /// **'Muscles under the exercise’s name'**
  String get settingMuscles;

  /// Setting: the button over the list of exercises.
  ///
  /// In en, this message translates to:
  /// **'Floating Rest Timer button'**
  String get settingRestButton;

  /// Setting: the button in the workout screen's header.
  ///
  /// In en, this message translates to:
  /// **'Superset button'**
  String get settingSupersetButton;

  /// Under settingRestButton and settingSupersetButton.
  ///
  /// In en, this message translates to:
  /// **'If off, it’s in the menu at the top'**
  String get settingElseInMenu;

  /// Chip in the set form: the set being added finishes the one before it (a failed set finished with less weight, a drop set) and is not one more set.
  ///
  /// In en, this message translates to:
  /// **'Completes last set'**
  String get setContinues;

  /// Chip in the dialog that edits a set: it finishes the one before it and is not one more set.
  ///
  /// In en, this message translates to:
  /// **'Completes the set before'**
  String get setContinuesBefore;

  /// Under a logged set that finishes the one before it. {number} is that set.
  ///
  /// In en, this message translates to:
  /// **'Completes set {number}'**
  String setPartOf(int number);

  /// As setPartOf, with the reps of the set and of what completes it up to here. Always two or more.
  ///
  /// In en, this message translates to:
  /// **'Completes set {number} · {reps} reps in all'**
  String setPartOfReps(int number, int reps);

  /// Confirmation before deleting a set that finishes the one before it.
  ///
  /// In en, this message translates to:
  /// **'Delete what completes set {number}? The set itself stays.'**
  String setsDeletePartBody(int number);

  /// Setting: shows the chip setContinues, which it quotes.
  ///
  /// In en, this message translates to:
  /// **'“Completes last set” button'**
  String get settingContinues;

  /// Under settingContinues.
  ///
  /// In en, this message translates to:
  /// **'To finish a failed set with less weight, or for drop sets'**
  String get settingContinuesBody;

  /// Under "Rest Timer" in Settings: what its page sets.
  ///
  /// In en, this message translates to:
  /// **'Preset times, what happens after a set, sound and vibration'**
  String get customiseRestTile;

  /// Button in the rest timer’s sheet that opens the page that sets it.
  ///
  /// In en, this message translates to:
  /// **'Customise the timer'**
  String get customiseRestMenu;

  /// Heading on the rest timer’s page: when a rest starts.
  ///
  /// In en, this message translates to:
  /// **'Starting'**
  String get customiseRestAfter;

  /// Heading on the rest timer’s page: its times and buttons.
  ///
  /// In en, this message translates to:
  /// **'In the timer'**
  String get customiseRestTimer;

  /// Heading on the rest timer’s page: sound, vibration, notification.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get customiseRestEnd;

  /// Setting: what a set that was just added does about the rest.
  ///
  /// In en, this message translates to:
  /// **'After a set'**
  String get settingRestAfterSet;

  /// Choice of settingRestAfterSet: a button in the message after the set.
  ///
  /// In en, this message translates to:
  /// **'Offer a rest'**
  String get settingRestAsk;

  /// Choice of settingRestAfterSet: the rest starts without a tap.
  ///
  /// In en, this message translates to:
  /// **'Start it by itself'**
  String get settingRestStart;

  /// Under settingRestStart.
  ///
  /// In en, this message translates to:
  /// **'For the exercise’s own time, else the coach’s, else the last one used. Not after a warm-up or between the exercises of a superset'**
  String get settingRestStartBody;

  /// Choice of settingRestAfterSet.
  ///
  /// In en, this message translates to:
  /// **'Do nothing'**
  String get settingRestNothing;

  /// Setting: the short rest offered between two exercises of a superset.
  ///
  /// In en, this message translates to:
  /// **'Rest inside a superset'**
  String get settingRestSuperset;

  /// Setting: the times to pick from in the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Preset times'**
  String get settingRestPresets;

  /// In the dialog of settingRestPresets.
  ///
  /// In en, this message translates to:
  /// **'From three to eight. Tap one to take it out.'**
  String get settingRestPresetsBody;

  /// Button in the dialog of settingRestPresets. {time} is like 01:30.
  ///
  /// In en, this message translates to:
  /// **'Add {time}'**
  String settingRestPresetAdd(String time);

  /// Screen reader: what a tap on a preset time does.
  ///
  /// In en, this message translates to:
  /// **'Take out {time}'**
  String settingRestPresetRemove(String time);

  /// Choice of the timer’s − and + buttons: two amounts of seconds.
  ///
  /// In en, this message translates to:
  /// **'{less} and {more} s'**
  String settingRestStepsValue(int less, int more);

  /// A short time in seconds.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String settingSeconds(int seconds);

  /// Setting: sound and vibration.
  ///
  /// In en, this message translates to:
  /// **'At the end of a rest'**
  String get settingRestEnd;

  /// Under settingAutomatic for settingRestEnd. Quotes settingsNotificationSound.
  ///
  /// In en, this message translates to:
  /// **'Vibrates, and sounds if “Notification sound” is on'**
  String get settingRestEndAuto;

  /// Choice of settingRestEnd.
  ///
  /// In en, this message translates to:
  /// **'Sound and vibration'**
  String get settingRestEndBoth;

  /// Choice of settingRestEnd.
  ///
  /// In en, this message translates to:
  /// **'Sound only'**
  String get settingRestEndSound;

  /// Choice of settingRestEnd.
  ///
  /// In en, this message translates to:
  /// **'Vibration only'**
  String get settingRestEndVibration;

  /// Choice of settingRestEnd.
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get settingRestEndSilent;

  /// Under settingRestEndSilent.
  ///
  /// In en, this message translates to:
  /// **'You still see that it is over'**
  String get settingRestEndSilentBody;

  /// Setting: the notification with Pause, − and +.
  ///
  /// In en, this message translates to:
  /// **'Countdown among the notifications'**
  String get settingRestOngoing;

  /// Under settingRestOngoing.
  ///
  /// In en, this message translates to:
  /// **'While you use other apps'**
  String get settingRestOngoingBody;

  /// Setting: how long the message with Undo stays.
  ///
  /// In en, this message translates to:
  /// **'Message after a set'**
  String get settingMessageTime;

  /// Choice of settingMessageTime.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get settingMessageShort;

  /// Choice of settingMessageTime.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingMessageNormal;

  /// Choice of settingMessageTime.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get settingMessageLong;

  /// Name of an Android notification channel.
  ///
  /// In en, this message translates to:
  /// **'Rest timer (no vibration)'**
  String get notifChannelRestNoVibration;

  /// Name of an Android notification channel.
  ///
  /// In en, this message translates to:
  /// **'Rest timer (no sound or vibration)'**
  String get notifChannelRestQuiet;

  /// Heading on the page that sets the workout screen: the coach’s row in the set form.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get customiseWorkoutCoach;

  /// Under customiseWorkoutCoach: where the rest of the coach is set.
  ///
  /// In en, this message translates to:
  /// **'The coach itself, your goal and the check-in are in Settings, under Workout.'**
  String get customiseWorkoutCoachBody;

  /// Setting: how much of the coach’s row shows in a workout.
  ///
  /// In en, this message translates to:
  /// **'Coach’s target'**
  String get settingCoachRow;

  /// Choice of settingCoachRow: the target with the parts chosen below it.
  ///
  /// In en, this message translates to:
  /// **'With details'**
  String get settingCoachRowAll;

  /// Choice of settingCoachRow: weight and reps, without plates, reason, warm-up and rest.
  ///
  /// In en, this message translates to:
  /// **'Target only'**
  String get settingCoachRowTarget;

  /// Under the choice Off of settingCoachRow.
  ///
  /// In en, this message translates to:
  /// **'The Coach tab stays as it is'**
  String get settingCoachRowOff;

  /// Setting: the plates under the coach’s target.
  ///
  /// In en, this message translates to:
  /// **'Plates per side'**
  String get settingCoachPlates;

  /// Setting: the short reason under the coach’s target.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get settingCoachReason;

  /// Under settingCoachReason. Quotes coachWhy.
  ///
  /// In en, this message translates to:
  /// **'“Why?” always has all of it'**
  String get settingCoachReasonBody;

  /// Setting: the coach’s button that plans warm-up sets. Quotes coachWarmupChip.
  ///
  /// In en, this message translates to:
  /// **'Warm-up sets button'**
  String get settingCoachWarmup;

  /// Setting: the coach’s button that starts a rest.
  ///
  /// In en, this message translates to:
  /// **'Suggested rest'**
  String get settingCoachRest;

  /// Setting: the question after the first working set.
  ///
  /// In en, this message translates to:
  /// **'Ask how it felt'**
  String get settingCoachRating;

  /// Under settingCoachRating.
  ///
  /// In en, this message translates to:
  /// **'If off, the coach learns from your sets alone'**
  String get settingCoachRatingBody;

  /// Setting: the banner that offers a deload on a stalled lift.
  ///
  /// In en, this message translates to:
  /// **'Offer a deload'**
  String get settingDeloadOffer;

  /// Under settingDeloadOffer.
  ///
  /// In en, this message translates to:
  /// **'When a lift stalls. The Coach tab shows the stall either way'**
  String get settingDeloadOfferBody;

  /// Screen title.
  ///
  /// In en, this message translates to:
  /// **'Customise Home'**
  String get customiseTitle;

  /// Help text.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Anything switched off is hidden from the home screen but keeps its place here, so you can switch it back on without losing your order.'**
  String get customiseBody;

  /// Warning.
  ///
  /// In en, this message translates to:
  /// **'Every section is switched off, so the home screen is empty.'**
  String get customiseAllOff;

  /// Section switched off.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get customiseHidden;

  /// Muscle map, empty.
  ///
  /// In en, this message translates to:
  /// **'No muscle groups recorded for this exercise yet — add some with Edit to see them highlighted.'**
  String get muscleMapNoGroups;

  /// Legend.
  ///
  /// In en, this message translates to:
  /// **'Muscles worked'**
  String get muscleMapWorked;

  /// Groups the diagram can't draw.
  ///
  /// In en, this message translates to:
  /// **'Not shown on the diagram: {groups}'**
  String muscleMapNotShown(String groups);

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Abs'**
  String get muscleAbs;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get muscleBack;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Biceps'**
  String get muscleBiceps;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Calves'**
  String get muscleCalves;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Chest'**
  String get muscleChest;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get muscleCore;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Forearms'**
  String get muscleForearms;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Full Body'**
  String get muscleFullBody;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Glutes'**
  String get muscleGlutes;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Hamstrings'**
  String get muscleHamstrings;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Obliques'**
  String get muscleObliques;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Quadriceps'**
  String get muscleQuadriceps;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Shoulders'**
  String get muscleShoulders;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Triceps'**
  String get muscleTriceps;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Front Delts'**
  String get muscleFrontDelts;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Side Delts'**
  String get muscleSideDelts;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Rear Delts'**
  String get muscleRearDelts;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Lats'**
  String get muscleLats;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Lower Back'**
  String get muscleLowerBack;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Traps'**
  String get muscleTraps;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Adductors'**
  String get muscleAdductors;

  /// Muscle group label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Neck'**
  String get muscleNeck;

  /// Bucket for exercises with no muscle group.
  ///
  /// In en, this message translates to:
  /// **'Untagged'**
  String get muscleUntagged;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Push'**
  String get categoryPush;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Pull'**
  String get categoryPull;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Legs'**
  String get categoryLegs;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Arms'**
  String get categoryArms;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get categoryCore;

  /// Category label for a stored default name.
  ///
  /// In en, this message translates to:
  /// **'Full Body'**
  String get categoryFullBody;

  /// Volume of exercises whose category was deleted.
  ///
  /// In en, this message translates to:
  /// **'Uncategorised'**
  String get categoryNone;

  /// Home-screen widget section label (caps, narrow).
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK'**
  String get widgetThisWeek;

  /// Home-screen widget: next to the ring's count.
  ///
  /// In en, this message translates to:
  /// **'of {goal}'**
  String widgetOfGoal(int goal);

  /// Home-screen widget: days left in the week, today included.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day left} other{{days} days left}}'**
  String widgetDaysLeft(int days);

  /// Home-screen widget section label (caps, narrow).
  ///
  /// In en, this message translates to:
  /// **'LAST {weeks} WEEKS'**
  String widgetLastWeeks(int weeks);

  /// Home-screen widget: sessions in the grid.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 session} other{{count} sessions}}'**
  String widgetSessions(int count);

  /// Home-screen widget: under 'of {goal}'.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{workout} other{workouts}}'**
  String widgetWorkoutsWord(int count);

  /// Rest timer, under the countdown.
  ///
  /// In en, this message translates to:
  /// **'paused'**
  String get restPaused;

  /// Rest timer, under the countdown.
  ///
  /// In en, this message translates to:
  /// **'remaining'**
  String get restRemaining;

  /// Workout reminder body.
  ///
  /// In en, this message translates to:
  /// **'Your workout is on the schedule for today.'**
  String get notifWorkoutBody;

  /// Weigh-in reminder body.
  ///
  /// In en, this message translates to:
  /// **'Log your body weight while it is fresh.'**
  String get notifWeighInBody;

  /// Rest timer done.
  ///
  /// In en, this message translates to:
  /// **'Time for your next set.'**
  String get notifRestDoneBody;

  /// Ongoing rest notification title, paused.
  ///
  /// In en, this message translates to:
  /// **'Rest paused'**
  String get notifRestPaused;

  /// Notification channel name (Android settings).
  ///
  /// In en, this message translates to:
  /// **'Rest timer'**
  String get notifChannelRest;

  /// Notification channel description.
  ///
  /// In en, this message translates to:
  /// **'Alerts you when a rest period ends.'**
  String get notifChannelRestBody;

  /// Notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Rest timer (silent)'**
  String get notifChannelRestSilent;

  /// Notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Rest timer controls'**
  String get notifChannelOngoing;

  /// Notification channel description.
  ///
  /// In en, this message translates to:
  /// **'The live rest countdown and its buttons, while a rest is running.'**
  String get notifChannelOngoingBody;

  /// Notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get notifChannelReminders;

  /// Notification channel description.
  ///
  /// In en, this message translates to:
  /// **'Your workout, weigh-in, and habit reminders.'**
  String get notifChannelRemindersBody;

  /// Notification channel name.
  ///
  /// In en, this message translates to:
  /// **'Reminders (silent)'**
  String get notifChannelRemindersSilent;

  /// Workout reminder title.
  ///
  /// In en, this message translates to:
  /// **'Time to train'**
  String get notifWorkoutTitle;

  /// Weigh-in reminder title.
  ///
  /// In en, this message translates to:
  /// **'Morning weigh-in'**
  String get notifWeighInTitle;

  /// Rest timer done.
  ///
  /// In en, this message translates to:
  /// **'Rest complete'**
  String get notifRestDone;

  /// Ongoing rest notification title.
  ///
  /// In en, this message translates to:
  /// **'Resting'**
  String get notifResting;

  /// Paused rest: time left.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String notifRestLeft(String time);

  /// Notification button.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get notifPause;

  /// Notification button.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get notifResume;

  /// PDF table column.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get pdfColSet;

  /// PDF table column.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get pdfColNote;

  /// PDF metadata title.
  ///
  /// In en, this message translates to:
  /// **'PlateLog — workout history'**
  String get pdfDocTitle;

  /// PDF heading.
  ///
  /// In en, this message translates to:
  /// **'Workout history'**
  String get pdfTitle;

  /// PDF footer.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {pages}'**
  String pdfPage(int page, int pages);

  /// PDF, empty.
  ///
  /// In en, this message translates to:
  /// **'No completed workouts yet.'**
  String get pdfNoWorkouts;

  /// PDF subtitle.
  ///
  /// In en, this message translates to:
  /// **'Generated {date} · {count, plural, =1{1 workout} other{{count} workouts}}'**
  String pdfGenerated(String date, int count);

  /// PDF stat label.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get pdfTime;

  /// PDF, empty workout.
  ///
  /// In en, this message translates to:
  /// **'No sets logged.'**
  String get pdfNoSets;

  /// PDF table column.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get pdfColExercise;

  /// PDF set note marker.
  ///
  /// In en, this message translates to:
  /// **'warm-up'**
  String get pdfWarmup;

  /// Set table column header (about 50 dp wide).
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get setsColumnReps;

  /// Settings tile and the goal dialog's title.
  ///
  /// In en, this message translates to:
  /// **'Training goal'**
  String get coachGoalSettingTitle;

  /// Goal name: the coach as it always was.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get coachGoalBalanced;

  /// Goal name.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get coachGoalStrength;

  /// Goal name (muscle size, hypertrophy).
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get coachGoalSize;

  /// Goal name.
  ///
  /// In en, this message translates to:
  /// **'Maintain'**
  String get coachGoalMaintain;

  /// Goal description.
  ///
  /// In en, this message translates to:
  /// **'Follows the rep ranges you already use.'**
  String get coachGoalBalancedBody;

  /// Goal description.
  ///
  /// In en, this message translates to:
  /// **'Fewer reps, heavier weights, a deload week sooner.'**
  String get coachGoalStrengthBody;

  /// Goal description.
  ///
  /// In en, this message translates to:
  /// **'At least 10 reps a set before the weight goes up.'**
  String get coachGoalSizeBody;

  /// Goal description.
  ///
  /// In en, this message translates to:
  /// **'Keeps your weights; they go up only when every set reaches the top of the range.'**
  String get coachGoalMaintainBody;

  /// Why sheet / coach card when the goal moved the rep range; goal = goal name.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max} for your goal ({goal}), your usual top is {usual}'**
  String coachRepRangeGoal(int min, int max, String goal, int usual);

  /// Coach tab card title with no block running.
  ///
  /// In en, this message translates to:
  /// **'Training block'**
  String get coachBlockTitle;

  /// Coach tab card body with no block running.
  ///
  /// In en, this message translates to:
  /// **'Plan 4–6 weeks of training that end in a deload week.'**
  String get coachBlockIdleBody;

  /// Button opening the block sheet.
  ///
  /// In en, this message translates to:
  /// **'Plan a block'**
  String get coachBlockPlan;

  /// Block sheet title.
  ///
  /// In en, this message translates to:
  /// **'Plan a training block'**
  String get coachBlockSheetTitle;

  /// Block sheet section label.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get coachBlockGoalLabel;

  /// Block sheet section label.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get coachBlockLengthLabel;

  /// Block length choice.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String coachBlockWeeks(int count);

  /// Block sheet summary; last = weeks − 1.
  ///
  /// In en, this message translates to:
  /// **'Weeks 1–{last}: normal training. Week {weeks}: deload, from {date}.'**
  String coachBlockSummary(int last, int weeks, String date);

  /// Training block sheet: label of the choice between steady and linear weeks.
  ///
  /// In en, this message translates to:
  /// **'Kind of weeks'**
  String get coachBlockStyleLabel;

  /// Training block style: every week is normal training.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get coachBlockStyleSteady;

  /// Training block style: fewer reps and more weight by the week.
  ///
  /// In en, this message translates to:
  /// **'Linear'**
  String get coachBlockStyleLinear;

  /// Training block sheet: what linear weeks are for.
  ///
  /// In en, this message translates to:
  /// **'Fewer reps and more weight by the week. It is for strength: studies see a small gain over steady training there, and none in muscle size.'**
  String get coachBlockLinearBody;

  /// Training block: which lifts a linear block changes.
  ///
  /// In en, this message translates to:
  /// **'Your main lifts follow it: {lifts}. The others go on as usual.'**
  String coachBlockLinearLifts(String lifts);

  /// Training block sheet: why linear can’t be chosen.
  ///
  /// In en, this message translates to:
  /// **'Linear weeks need a main lift done for 12 reps or fewer, with 3 sessions or more.'**
  String get coachBlockLinearNone;

  /// Training block sheet: shown until the lifter has done a whole linear block.
  ///
  /// In en, this message translates to:
  /// **'New: its numbers come from studies and common practice, not from your own training yet.'**
  String get coachBlockLinearNew;

  /// Training block sheet: one week of a linear block, e.g. Week 1: more reps, lighter.
  ///
  /// In en, this message translates to:
  /// **'Week {week}: {what}'**
  String coachBlockWeekLine(int week, String what);

  /// A week of a linear block, after "Week 1:" or "This week:".
  ///
  /// In en, this message translates to:
  /// **'more reps, lighter'**
  String get coachBlockWeekLight;

  /// A week of a linear block, after "Week 2:" or "This week:".
  ///
  /// In en, this message translates to:
  /// **'your usual reps, close to your best'**
  String get coachBlockWeekUsual;

  /// A week of a linear block, after "Week 3:" or "This week:".
  ///
  /// In en, this message translates to:
  /// **'fewer reps, heavier'**
  String get coachBlockWeekHeavy;

  /// A week of a linear block, after "Week 4:" or "This week:".
  ///
  /// In en, this message translates to:
  /// **'the heaviest, for a rep more than your best'**
  String get coachBlockWeekPeak;

  /// The last week of a linear block, after "Week 5:".
  ///
  /// In en, this message translates to:
  /// **'deload, from {date}'**
  String coachBlockWeekDeload(String date);

  /// Running linear block: what the week is.
  ///
  /// In en, this message translates to:
  /// **'This week: {what}.'**
  String coachBlockThisWeek(String what);

  /// Running linear block: what the next week is.
  ///
  /// In en, this message translates to:
  /// **'Next week: {what}.'**
  String coachBlockNextWeek(String what);

  /// Block sheet button.
  ///
  /// In en, this message translates to:
  /// **'Start block'**
  String get coachBlockStart;

  /// Running block's name with the Balanced goal.
  ///
  /// In en, this message translates to:
  /// **'Training block'**
  String get coachBlockNameBalanced;

  /// Running block's name.
  ///
  /// In en, this message translates to:
  /// **'Strength block'**
  String get coachBlockNameStrength;

  /// Running block's name.
  ///
  /// In en, this message translates to:
  /// **'Size block'**
  String get coachBlockNameSize;

  /// Running block's name.
  ///
  /// In en, this message translates to:
  /// **'Maintenance block'**
  String get coachBlockNameMaintain;

  /// Running block card title; name = block name.
  ///
  /// In en, this message translates to:
  /// **'{name} · week {week} of {weeks}'**
  String coachBlockRunningTitle(String name, int week, int weeks);

  /// Running block card body.
  ///
  /// In en, this message translates to:
  /// **'Deload week from {date}.'**
  String coachBlockDeloadFrom(String date);

  /// Last pill of the block's week strip (about 70 dp wide).
  ///
  /// In en, this message translates to:
  /// **'Deload'**
  String get coachBlockDeloadPill;

  /// Semantics label of the week strip.
  ///
  /// In en, this message translates to:
  /// **'Weeks of the training block'**
  String get coachBlockStripLabel;

  /// Running block card button.
  ///
  /// In en, this message translates to:
  /// **'End block'**
  String get coachBlockEnd;

  /// Confirm dialog title.
  ///
  /// In en, this message translates to:
  /// **'End the training block?'**
  String get coachBlockEndTitle;

  /// Confirm dialog body.
  ///
  /// In en, this message translates to:
  /// **'Its deload week comes off the plan. Your goal stays as it is.'**
  String get coachBlockEndBody;

  /// Confirm dialog button.
  ///
  /// In en, this message translates to:
  /// **'End it'**
  String get coachBlockEndConfirm;

  /// Exercise form: heading of the rest, reps and effort the lifter chooses.
  ///
  /// In en, this message translates to:
  /// **'Your targets'**
  String get exerciseFormTargets;

  /// Exercise form: under the heading of the targets.
  ///
  /// In en, this message translates to:
  /// **'Optional. What you leave empty is up to the coach.'**
  String get exerciseFormTargetsBody;

  /// Exercise form: the rest for this exercise.
  ///
  /// In en, this message translates to:
  /// **'Rest after a set'**
  String get exerciseFormRest;

  /// Exercise form: no rest or effort chosen.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get exerciseFormTargetNone;

  /// Exercise form: bottom of the lifter’s own rep range.
  ///
  /// In en, this message translates to:
  /// **'Reps from'**
  String get exerciseFormRepsFrom;

  /// Exercise form: top of the lifter’s own rep range.
  ///
  /// In en, this message translates to:
  /// **'Reps to'**
  String get exerciseFormRepsTo;

  /// Exercise form: helper text of the rep range when reps count both sides.
  ///
  /// In en, this message translates to:
  /// **'On each side'**
  String get exerciseFormRepsSideHelp;

  /// Exercise form: the rep range is incomplete or the wrong way round.
  ///
  /// In en, this message translates to:
  /// **'Fill in both, from 1 to {max}, the lower one first'**
  String exerciseFormRepsInvalid(int max);

  /// Exercise form: the RPE the lifter aims for.
  ///
  /// In en, this message translates to:
  /// **'Effort to aim for (RPE)'**
  String get exerciseFormTargetRpe;

  /// Exercise form switch.
  ///
  /// In en, this message translates to:
  /// **'Reps count both sides'**
  String get exerciseFormRepsBothSides;

  /// Exercise form switch subtitle.
  ///
  /// In en, this message translates to:
  /// **'For one-arm or alternating lifts logged as the total: 16 means 8 a side'**
  String get exerciseFormRepsBothSidesBody;

  /// Exercise form: heading of the load type selector.
  ///
  /// In en, this message translates to:
  /// **'What the weight means'**
  String get exerciseFormLoadType;

  /// Load type segment: the logged weight is the load.
  ///
  /// In en, this message translates to:
  /// **'Load'**
  String get loadTypeExternal;

  /// Load type segment: body weight plus added weight.
  ///
  /// In en, this message translates to:
  /// **'Bodyweight'**
  String get loadTypeBodyweight;

  /// Load type segment: body weight minus assistance.
  ///
  /// In en, this message translates to:
  /// **'Assisted'**
  String get loadTypeAssisted;

  /// Help line under the load type selector, Load.
  ///
  /// In en, this message translates to:
  /// **'The weight you lift, as logged'**
  String get loadTypeExternalBody;

  /// Help line under the load type selector, Bodyweight.
  ///
  /// In en, this message translates to:
  /// **'Your body weight plus a belt or vest: log the added weight, 0 for none'**
  String get loadTypeBodyweightBody;

  /// Help line under the load type selector, Assisted.
  ///
  /// In en, this message translates to:
  /// **'A machine or band helps: log the assistance, more is easier'**
  String get loadTypeAssistedBody;

  /// Set weight field label for a bodyweight exercise.
  ///
  /// In en, this message translates to:
  /// **'Added weight'**
  String get setAddedWeight;

  /// Set weight field label for an assisted exercise.
  ///
  /// In en, this message translates to:
  /// **'Assistance'**
  String get setAssistance;

  /// Exercise details banner title.
  ///
  /// In en, this message translates to:
  /// **'Looks like a bodyweight lift'**
  String get bodyweightHintTitle;

  /// Exercise details banner body.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its working set was logged under 1 kg.} other{All {count} working sets were logged under 1 kg.}} Mark it as bodyweight so the coach and the charts read it right?'**
  String bodyweightHintBody(int count);

  /// Dismisses the bodyweight banner for good.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get bodyweightHintNotNow;

  /// Bodyweight banner action.
  ///
  /// In en, this message translates to:
  /// **'Mark as bodyweight'**
  String get bodyweightHintMark;

  /// Confirmation dialog title.
  ///
  /// In en, this message translates to:
  /// **'Mark {name} as bodyweight?'**
  String bodyweightHintDialogTitle(String name);

  /// Confirmation dialog body.
  ///
  /// In en, this message translates to:
  /// **'From now on the weight you log is what you add with a belt or vest, 0 for none. The sets logged under 1 kg can become 0 kg added (a copy of your data is kept first), or stay as they are.'**
  String get bodyweightHintDialogBody;

  /// Dialog action: mark bodyweight without rewriting sets.
  ///
  /// In en, this message translates to:
  /// **'Keep weights'**
  String get bodyweightHintKeep;

  /// Dialog action: rewrite the placeholder weights to 0.
  ///
  /// In en, this message translates to:
  /// **'Set them to 0 kg'**
  String get bodyweightHintRewrite;

  /// Snackbar after marking.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Marked as bodyweight} =1{Marked as bodyweight, 1 set set to 0 kg} other{Marked as bodyweight, {count} sets set to 0 kg}}'**
  String bodyweightHintDone(int count);

  /// Coach: body weight alone, as a load (bodyweight or assisted lift with nothing added).
  ///
  /// In en, this message translates to:
  /// **'BW'**
  String get coachLoadBody;

  /// Coach: body weight plus added load.
  ///
  /// In en, this message translates to:
  /// **'BW + {weight}'**
  String coachLoadAdded(String weight);

  /// Coach: body weight minus assistance.
  ///
  /// In en, this message translates to:
  /// **'BW − {weight}'**
  String coachLoadAssisted(String weight);

  /// Coach reason: bodyweight rep ladder.
  ///
  /// In en, this message translates to:
  /// **'{reps} reps on every set: aim for {target}. Weight goes on once you reach {cap}.'**
  String coachReasonBodyweightMoreReps(int reps, int target, int cap);

  /// Coach reason: bodyweight lift reached the rep cap.
  ///
  /// In en, this message translates to:
  /// **'{reps} reps, at least {cap}: time to add weight with a belt or a vest.'**
  String coachReasonBodyweightAddLoad(int reps, int cap);

  /// Coach reason: an assisted lift reached zero assistance.
  ///
  /// In en, this message translates to:
  /// **'You no longer need assistance: switch this lift to Bodyweight in its settings.'**
  String get coachReasonAssistanceDone;

  /// Coach card: a bodyweight or assisted lift with no body weight logged.
  ///
  /// In en, this message translates to:
  /// **'Log your body weight (Progress → Body Weight) and the coach can plan this lift.'**
  String get coachUnsupportedBodyWeight;

  /// Progress stat card label for a bodyweight lift (upper case like MAX WEIGHT).
  ///
  /// In en, this message translates to:
  /// **'MOST ADDED'**
  String get progressMostAdded;

  /// Progress stat card label for an assisted lift.
  ///
  /// In en, this message translates to:
  /// **'LEAST ASSISTANCE'**
  String get progressLeastAssistance;

  /// Chart description, top set metric, bodyweight lift.
  ///
  /// In en, this message translates to:
  /// **'Most weight added that session (BW = none)'**
  String get metricAddedBody;

  /// Chart description, top set metric, assisted lift.
  ///
  /// In en, this message translates to:
  /// **'Least assistance used that session: lower is better'**
  String get metricAssistanceBody;

  /// Chart description suffix for e1RM and volume of a bodyweight or assisted lift.
  ///
  /// In en, this message translates to:
  /// **'On body weight plus added load, or minus assistance'**
  String get metricEffectiveBody;

  /// Rep maxes card body for a bodyweight lift.
  ///
  /// In en, this message translates to:
  /// **'Most weight added for at least that many reps, all-time'**
  String get progressRepMaxesAddedBody;

  /// Rep maxes card body for an assisted lift.
  ///
  /// In en, this message translates to:
  /// **'Least assistance for at least that many reps, all-time'**
  String get progressRepMaxesAssistedBody;

  /// Note under the volume-by-muscle-group subtitle when the library has such lifts.
  ///
  /// In en, this message translates to:
  /// **'Bodyweight and assisted lifts count by sets here, not by weight.'**
  String get analyticsBodyweightBySets;

  /// Restore refused.
  ///
  /// In en, this message translates to:
  /// **'This encrypted file was made by a newer version of PlateLog. Update the app first.'**
  String get backupErrorSealedNewer;

  /// Restore refused.
  ///
  /// In en, this message translates to:
  /// **'The encrypted file is damaged.'**
  String get backupErrorSealedDamaged;

  /// Restore refused.
  ///
  /// In en, this message translates to:
  /// **'This is an archive of body photos, not a backup.'**
  String get backupErrorPhotos;

  /// Why no backup was written.
  ///
  /// In en, this message translates to:
  /// **'Backups are encrypted, but the key isn’t on this phone. Set the passphrase again in Settings → Backups.'**
  String get backupFailureKeyMissing;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The file is not valid JSON.'**
  String get backupErrorNotJson;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'This is not a PlateLog backup (JSON \"Everything\" export).'**
  String get backupErrorNotBackup;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The backup has no schema version.'**
  String get backupErrorNoVersion;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'This backup was made by a newer version of the app (schema version {found}; this one knows up to {known}). Update the app, then restore.'**
  String backupErrorNewer(int found, int known);

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The backup has no tables.'**
  String get backupErrorNoTables;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The backup is damaged: some of its data is not in the expected shape.'**
  String get backupErrorDamaged;

  /// Restore error.
  ///
  /// In en, this message translates to:
  /// **'The backup is cut short or damaged: it can\'t be read to the end. Try another copy.'**
  String get backupErrorTruncated;

  /// Restore error. names is a list of backupTableName.
  ///
  /// In en, this message translates to:
  /// **'The backup is incomplete. Missing: {names}.'**
  String backupErrorMissing(String names);

  /// Restore error. details is a list of backupCountItem.
  ///
  /// In en, this message translates to:
  /// **'The backup doesn\'t hold what was saved in it: {details}.'**
  String backupErrorCounts(String details);

  /// Restore error. names is a list of backupTableName.
  ///
  /// In en, this message translates to:
  /// **'The backup is damaged. Missing or invalid values in: {names}.'**
  String backupErrorInvalidRows(String names);

  /// Restore error. names is a list of backupTableName.
  ///
  /// In en, this message translates to:
  /// **'The backup is damaged. Repeated entries in: {names}.'**
  String backupErrorDuplicates(String names);

  /// Follows the file name and a colon
  ///
  /// In en, this message translates to:
  /// **'it couldn\'t be written: {error}'**
  String backupFailureNotWritten(String error);

  /// Follows the file name and a colon
  ///
  /// In en, this message translates to:
  /// **'the file isn\'t there after saving it.'**
  String get backupFailureMissing;

  /// Follows the file name and a colon
  ///
  /// In en, this message translates to:
  /// **'it can\'t be read back: {error}'**
  String backupFailureUnreadable(String error);

  /// Follows the file name and a colon
  ///
  /// In en, this message translates to:
  /// **'the file doesn\'t hold what was saved: it is cut short or damaged.'**
  String get backupFailureDamaged;

  /// Follows the file name and a colon; the error names tables in English
  ///
  /// In en, this message translates to:
  /// **'the file is as saved, but some data in the app is not valid and it could not be restored: {error}'**
  String backupFailureNotRestorable(String error);

  /// Trial restore: loading the backup into a separate database failed
  ///
  /// In en, this message translates to:
  /// **'The backup couldn\'t be loaded: {error}'**
  String backupTrialFailed(String error);

  /// Trial restore: rows are missing after loading. details is a list of backupCountItem
  ///
  /// In en, this message translates to:
  /// **'Not all of the backup could be loaded: {details}.'**
  String backupTrialIncomplete(String details);

  /// Trial restore: the database check after loading failed
  ///
  /// In en, this message translates to:
  /// **'The backup loads, but the data in it is damaged: {error}'**
  String backupTrialUnsound(String error);

  /// How many rows a backup has out of how many were saved, e.g. "sets (120 of 1450)".
  ///
  /// In en, this message translates to:
  /// **'{name} ({found} of {expected})'**
  String backupCountItem(String name, int found, int expected);

  /// What a database table holds, lower case, for lists in the restore errors.
  ///
  /// In en, this message translates to:
  /// **'{table, select, user_profiles{profile and settings} exercise_categories{categories} exercises{exercises} workout_sessions{workouts} exercise_sets{sets} weight_entries{body weight} workout_templates{templates} workout_exercise_groups{supersets} body_measurements{measurements} coach_feedback{coach ratings} readiness{check-ins} daily_habits{habits} foods{your foods} food_entries{food eaten} habit_definitions{habit settings} habit_logs{habits by day} meal_templates{saved meals} meal_template_items{foods of saved meals} other{other data}}'**
  String backupTableName(String table);

  /// Restore dialog warning: the checksum differs.
  ///
  /// In en, this message translates to:
  /// **'This file was changed after PlateLog wrote it.'**
  String get backupWarningChanged;

  /// Restore dialog warning. "Deleted exercise" is the stored name, in English in every language.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set belongs to an exercise that isn\'t in the file. It is kept under “Deleted exercise”.} other{{count} sets belong to exercises that aren\'t in the file. They are kept under “Deleted exercise”.}}'**
  String backupWarningNoExercise(int count);

  /// Restore dialog warning.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry refers to data that isn\'t in the file and may not show.} other{{count} entries refer to data that isn\'t in the file and may not show.}}'**
  String backupWarningReferences(int count);

  /// Why sheet / coach card when the goal moved the range of a lift whose reps count both sides; min/max/usual are totals.
  ///
  /// In en, this message translates to:
  /// **'Rep range {min}–{max} for your goal ({goal}), {sideMin}–{sideMax} a side, your usual top is {usual}'**
  String coachRepRangeGoalBothSides(
    int min,
    int max,
    String goal,
    int sideMin,
    int sideMax,
    int usual,
  );

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Chest'**
  String get regionChest;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Pushes the arms forward and draws them together.'**
  String get regionChestRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Keep your shoulder blades back and down: if the shoulders slide forward, they take over the work.'**
  String get regionChestCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Shoulders'**
  String get regionShoulders;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Raise the arm in every direction and steady the body’s most mobile joint.'**
  String get regionShouldersRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Raise the weights slightly in front of you, not straight out to the side.'**
  String get regionShouldersCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Rear delts'**
  String get regionRearDelts;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Pull the arm backwards and keep the shoulder open.'**
  String get regionRearDeltsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Lead with the elbows, going wide, and leave the shoulder blades almost still.'**
  String get regionRearDeltsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Traps'**
  String get regionTraps;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Move and steady the shoulder blades; hold up the neck and your posture.'**
  String get regionTrapsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'When you pull, think of squeezing the shoulder blades together, not of shrugging.'**
  String get regionTrapsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Lats'**
  String get regionLats;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Bring the arms from overhead down to the body: they give the back its width.'**
  String get regionLatsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Pull with your elbows, as if your hands were only hooks.'**
  String get regionLatsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Lower back'**
  String get regionLowerBack;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Keeps the spine straight when you bend or lift.'**
  String get regionLowerBackRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Deadlifts and squats already work it: a neutral back comes before more weight.'**
  String get regionLowerBackCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Abs'**
  String get regionAbs;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Link the chest to the pelvis and stop the back from arching.'**
  String get regionAbsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Breathe all the way out at the end of the movement: you will feel it far more.'**
  String get regionAbsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Obliques'**
  String get regionObliques;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Turn the torso and stop it from bending sideways.'**
  String get regionObliquesRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Slow and controlled, with no swing.'**
  String get regionObliquesCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Biceps'**
  String get regionBiceps;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Bend the elbow and turn the palm up.'**
  String get regionBicepsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Elbows still beside your body, two or three seconds on the way down.'**
  String get regionBicepsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Triceps'**
  String get regionTriceps;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Straighten the elbow: they are the largest part of the arm.'**
  String get regionTricepsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Go to full extension without snapping into it.'**
  String get regionTricepsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Forearms'**
  String get regionForearms;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Move the wrist and fingers, and decide how strong your grip is.'**
  String get regionForearmsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'They grow with pulls and deadlifts if you don’t always use straps.'**
  String get regionForearmsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Glutes'**
  String get regionGlutes;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Extend the hip: walking, climbing, jumping, standing up.'**
  String get regionGlutesRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Pause for a second at the top with your pelvis tucked, without arching your back.'**
  String get regionGlutesCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Quads'**
  String get regionQuads;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Straighten the knee and brake you on the way down.'**
  String get regionQuadsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Go as low as your pelvis stays still; knees follow the toes.'**
  String get regionQuadsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Hamstrings'**
  String get regionHamstrings;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Bend the knee and extend the hip.'**
  String get regionHamstringsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'In Romanian deadlifts push your hips back; don’t just lower your torso.'**
  String get regionHamstringsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Inner thighs'**
  String get regionAdductors;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Close the legs and steady the pelvis.'**
  String get regionAdductorsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Deep squats and lunges already train them well.'**
  String get regionAdductorsCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Calves'**
  String get regionCalves;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Push you off the ground at every step.'**
  String get regionCalvesRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Pause at the bottom, in the stretch, and come all the way up.'**
  String get regionCalvesCue;

  /// Name of a muscle area on the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Shins'**
  String get regionShins;

  /// What the muscle does, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Lift the foot and cushion every step.'**
  String get regionShinsRole;

  /// How to feel the muscle work, in its sheet on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Walk on your heels or raise your toes against a wall.'**
  String get regionShinsCue;

  /// Title of the Body screen and its Home card.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get bodyTitle;

  /// Customise home: the Body card.
  ///
  /// In en, this message translates to:
  /// **'Body and habits'**
  String get homeBlockBody;

  /// Body screen tab.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get bodyTabToday;

  /// Body screen tab: measurements and the figure.
  ///
  /// In en, this message translates to:
  /// **'Shape'**
  String get bodyTabShape;

  /// Body screen tab.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get bodyTabPhotos;

  /// Body screen tab.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get bodyTabPlan;

  /// Body screen tab.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get bodyTabProgress;

  /// Menu on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Studio light'**
  String get bodyLight;

  /// Studio light: follows the clock.
  ///
  /// In en, this message translates to:
  /// **'Time of day'**
  String get bodyLightAuto;

  /// Studio light.
  ///
  /// In en, this message translates to:
  /// **'Dawn'**
  String get bodyLightDawn;

  /// Studio light.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get bodyLightDay;

  /// Studio light.
  ///
  /// In en, this message translates to:
  /// **'Sunset'**
  String get bodyLightSunset;

  /// Studio light.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get bodyLightNight;

  /// Screen reader label of the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Your 3D figure. Drag to turn it, tap a muscle to learn about it.'**
  String get bodyFigureLabel;

  /// Turns the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get bodyViewFront;

  /// Turns the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Side'**
  String get bodyViewSide;

  /// Turns the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get bodyViewBack;

  /// Which sets light up the 3D body.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get bodyPeriodToday;

  /// Which sets light up the 3D body: the last 7 or 30 days, very short.
  ///
  /// In en, this message translates to:
  /// **'{days} d'**
  String bodyPeriodDays(int days);

  /// Under the day’s score.
  ///
  /// In en, this message translates to:
  /// **'of 100'**
  String get bodyScoreOf;

  /// Screen reader label.
  ///
  /// In en, this message translates to:
  /// **'Today’s score: {points} of 100'**
  String bodyScoreLabel(int points);

  /// Title when every planned set of today is done.
  ///
  /// In en, this message translates to:
  /// **'All done'**
  String get bodyAllDone;

  /// Title when the week’s workouts are done.
  ///
  /// In en, this message translates to:
  /// **'Rest day'**
  String get bodyRestDay;

  /// Under Rest day.
  ///
  /// In en, this message translates to:
  /// **'This week’s workouts are done. Today only habits count.'**
  String get bodyRestDayBody;

  /// Title when there is no template to suggest.
  ///
  /// In en, this message translates to:
  /// **'No workout planned'**
  String get bodyNoWorkout;

  /// Under No workout planned.
  ///
  /// In en, this message translates to:
  /// **'Build a week in the Plan tab, or start an empty workout.'**
  String get bodyNoWorkoutBody;

  /// Under today’s workout.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set to go} other{{count} sets to go}}'**
  String bodySetsLeft(int count);

  /// Under today’s workout when it is finished.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set done} other{{count} sets done}}'**
  String bodySetsDone(int count);

  /// Weeks in a row with a workout.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active week} other{{count} active weeks}}'**
  String bodyActiveWeeks(int count);

  /// Energy slider.
  ///
  /// In en, this message translates to:
  /// **'How do you feel?'**
  String get bodyFeelTitle;

  /// Energy not chosen yet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get bodyFeelUnset;

  /// Energy 1 of 5.
  ///
  /// In en, this message translates to:
  /// **'Drained'**
  String get bodyFeel1;

  /// Energy 2 of 5.
  ///
  /// In en, this message translates to:
  /// **'Tired'**
  String get bodyFeel2;

  /// Energy 3 of 5.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get bodyFeel3;

  /// Energy 4 of 5.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get bodyFeel4;

  /// Energy 5 of 5.
  ///
  /// In en, this message translates to:
  /// **'At my best'**
  String get bodyFeel5;

  /// Under the energy slider.
  ///
  /// In en, this message translates to:
  /// **'If you’re tired, move it down: today’s plan gets lighter.'**
  String get bodyFeelHint;

  /// Under the energy slider when it is low.
  ///
  /// In en, this message translates to:
  /// **'One set fewer per exercise today. Showing up is what counts.'**
  String get bodyFeelLight;

  /// Card on the Body screen.
  ///
  /// In en, this message translates to:
  /// **'Today’s sets'**
  String get bodySetsTitle;

  /// Card on the Body screen before a workout starts.
  ///
  /// In en, this message translates to:
  /// **'Next workout'**
  String get bodySetsNext;

  /// Sets done of an exercise.
  ///
  /// In en, this message translates to:
  /// **'{done} of {planned}'**
  String bodySetsOf(int done, int planned);

  /// Habit tile.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get bodyHabitWater;

  /// Habit tile.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get bodyHabitSleep;

  /// Habit tile.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get bodyHabitSteps;

  /// After the number of glasses; keep it short.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{glass} other{glasses}}'**
  String bodyHabitWaterUnit(int count);

  /// Tooltip of a habit’s plus button.
  ///
  /// In en, this message translates to:
  /// **'More: {habit}'**
  String bodyHabitMore(String habit);

  /// Tooltip of a habit’s minus button.
  ///
  /// In en, this message translates to:
  /// **'Less: {habit}'**
  String bodyHabitLess(String habit);

  /// Screen reader: a habit’s progress.
  ///
  /// In en, this message translates to:
  /// **'{value} of {target}'**
  String bodyHabitProgress(String value, String target);

  /// Muscle sheet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No sets in the last 7 days.} =1{1 set in the last 7 days.} other{{count} sets in the last 7 days.}}'**
  String bodyMuscleSets(int count);

  /// Muscle sheet, after the week’s sets.
  ///
  /// In en, this message translates to:
  /// **'A good weekly volume.'**
  String get bodyMuscleSetsGood;

  /// Heading in the muscle sheet.
  ///
  /// In en, this message translates to:
  /// **'To feel it work'**
  String get bodyMuscleFeel;

  /// Heading in the muscle sheet.
  ///
  /// In en, this message translates to:
  /// **'Your exercises for it'**
  String get bodyMuscleExercises;

  /// Muscle sheet.
  ///
  /// In en, this message translates to:
  /// **'No exercise in your library lists this muscle.'**
  String get bodyMuscleNoExercises;

  /// Muscle sheet button: an extra set in the plan.
  ///
  /// In en, this message translates to:
  /// **'Make it a priority'**
  String get bodyMusclePriority;

  /// Muscle sheet button.
  ///
  /// In en, this message translates to:
  /// **'Remove from priorities'**
  String get bodyMusclePriorityOn;

  /// Muscle sheet and plan.
  ///
  /// In en, this message translates to:
  /// **'Priority muscles get one more set in every exercise of the plan that trains them first.'**
  String get bodyMusclePriorityHint;

  /// Number field: value outside the range, e.g. "Between 45–190".
  ///
  /// In en, this message translates to:
  /// **'Between {range}'**
  String bodyNumberRange(String range);

  /// Sheet to type a habit’s value.
  ///
  /// In en, this message translates to:
  /// **'Glasses of about 250 ml.'**
  String get bodyHabitWaterHint;

  /// Shape tab heading.
  ///
  /// In en, this message translates to:
  /// **'Your figure'**
  String get bodyShapeTitle;

  /// Shape tab, under the heading.
  ///
  /// In en, this message translates to:
  /// **'It takes your measurements: a tape around the model reads the same. What you haven’t measured is estimated and marked ≈. Tap a value to change it.'**
  String get bodyShapeIntro;

  /// Shape tab: the body today.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get bodyNow;

  /// Shape tab: the forecast.
  ///
  /// In en, this message translates to:
  /// **'In 12 weeks'**
  String get bodyIn12Weeks;

  /// Shape tab, forecast on.
  ///
  /// In en, this message translates to:
  /// **'A careful simulation for “{goal}”, not a promise.'**
  String bodyForecastNote(String goal);

  /// Shape tab card.
  ///
  /// In en, this message translates to:
  /// **'Basics'**
  String get bodyBasics;

  /// Which base figure the body starts from; before Male and Female.
  ///
  /// In en, this message translates to:
  /// **'Figure'**
  String get bodySex;

  /// Base figure.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get bodySexMale;

  /// Base figure.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get bodySexFemale;

  /// Profile field.
  ///
  /// In en, this message translates to:
  /// **'Year of birth'**
  String get bodyBirthYear;

  /// Under the year of birth field.
  ///
  /// In en, this message translates to:
  /// **'For the calories in your plan. Only the year is kept.'**
  String get bodyBirthYearHint;

  /// Profile field.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get bodyHeight;

  /// Profile field.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get bodyWeight;

  /// Under the weight field.
  ///
  /// In en, this message translates to:
  /// **'Saved as today’s weigh-in.'**
  String get bodyWeightHint;

  /// Age next to the year of birth.
  ///
  /// In en, this message translates to:
  /// **'{years, plural, =1{1 year} other{{years} years}}'**
  String bodyAge(int years);

  /// Shape tab card.
  ///
  /// In en, this message translates to:
  /// **'Tape measurements'**
  String get bodyTape;

  /// Under the tape measurements.
  ///
  /// In en, this message translates to:
  /// **'Snug, not tight. New values are saved with today’s date.'**
  String get bodyTapeHint;

  /// After a girth that was not measured.
  ///
  /// In en, this message translates to:
  /// **'estimate'**
  String get bodyEstimated;

  /// Callout on the figure.
  ///
  /// In en, this message translates to:
  /// **'Arm'**
  String get bodyGirthArm;

  /// Callout on the figure.
  ///
  /// In en, this message translates to:
  /// **'Thigh'**
  String get bodyGirthThigh;

  /// Callout on the figure.
  ///
  /// In en, this message translates to:
  /// **'Calf'**
  String get bodyGirthCalf;

  /// Left arm.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get bodyLeft;

  /// Right arm.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get bodyRight;

  /// Left thigh.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get bodyLeftThigh;

  /// Right thigh.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get bodyRightThigh;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'Just below the larynx, sloping slightly down at the front.'**
  String get bodyHowNeck;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'At nipple height, arms down, after breathing out.'**
  String get bodyHowChest;

  /// How to measure, male base.
  ///
  /// In en, this message translates to:
  /// **'At the navel, belly relaxed.'**
  String get bodyHowWaistMale;

  /// How to measure, female base.
  ///
  /// In en, this message translates to:
  /// **'At the narrowest point, above the navel. The body fat formula needs it there.'**
  String get bodyHowWaistFemale;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'At the widest point of the buttocks, feet together.'**
  String get bodyHowHips;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'Halfway between shoulder and elbow, arm relaxed.'**
  String get bodyHowArm;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'Just below the buttock, weight on both legs.'**
  String get bodyHowThigh;

  /// How to measure.
  ///
  /// In en, this message translates to:
  /// **'At the widest point, standing.'**
  String get bodyHowCalf;

  /// Shape tab card.
  ///
  /// In en, this message translates to:
  /// **'What your body says'**
  String get bodyReadingTitle;

  /// Under a percentage.
  ///
  /// In en, this message translates to:
  /// **'body fat'**
  String get bodyFat;

  /// Under a percentage the lifter logged.
  ///
  /// In en, this message translates to:
  /// **'body fat, logged'**
  String get bodyFatLogged;

  /// Under a percentage from the Navy formula.
  ///
  /// In en, this message translates to:
  /// **'body fat, from the tape'**
  String get bodyFatTape;

  /// Under a percentage from estimated girths.
  ///
  /// In en, this message translates to:
  /// **'body fat, rough guess'**
  String get bodyFatGuess;

  /// Under a ratio.
  ///
  /// In en, this message translates to:
  /// **'waist ÷ height'**
  String get bodyWaistToHeight;

  /// Under a ratio.
  ///
  /// In en, this message translates to:
  /// **'chest ÷ waist'**
  String get bodyChestToWaist;

  /// Shape tab advice.
  ///
  /// In en, this message translates to:
  /// **'Your weight is under the reference range for your height. See a doctor before training hard: eating enough comes first.'**
  String get bodyReadUnderweight;

  /// Shape tab advice.
  ///
  /// In en, this message translates to:
  /// **'Your waist is over half your height. Weights two to four times a week, steps every day and regular sleep work well together.'**
  String get bodyReadWaistOver;

  /// Shape tab advice.
  ///
  /// In en, this message translates to:
  /// **'Your waist is under half your height, the reference used for health: you can focus on strength and muscle.'**
  String get bodyReadWaistFine;

  /// Shape tab advice.
  ///
  /// In en, this message translates to:
  /// **'Measure neck, waist and hips to make the body fat estimate more reliable.'**
  String get bodyReadMeasure;

  /// Shape tab advice; a list of muscles in lower case.
  ///
  /// In en, this message translates to:
  /// **'Worked little this week: {muscles}.'**
  String bodyReadBehind(String muscles);

  /// Shape tab, small print.
  ///
  /// In en, this message translates to:
  /// **'Body fat uses the US Navy tape formula, or the RFM formula when only the waist is measured: both can be several points off. PlateLog guides training; it doesn’t diagnose.'**
  String get bodyReadNote;

  /// Shape tab, nothing to read yet.
  ///
  /// In en, this message translates to:
  /// **'Add your height and weight for a reading of your numbers.'**
  String get bodyReadIncomplete;

  /// Home card: today’s sets.
  ///
  /// In en, this message translates to:
  /// **'{planned, plural, =1{{done} of 1 set} other{{done} of {planned} sets}}'**
  String bodyCardSets(int done, int planned);

  /// Plan tab heading.
  ///
  /// In en, this message translates to:
  /// **'Your plan'**
  String get bodyPlanTitle;

  /// Plan tab, under the heading.
  ///
  /// In en, this message translates to:
  /// **'The figure shows what this week trains.'**
  String get bodyPlanIntro;

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get bodyGoalTitle;

  /// Plan goal.
  ///
  /// In en, this message translates to:
  /// **'More muscle'**
  String get bodyGoalMuscle;

  /// Plan goal.
  ///
  /// In en, this message translates to:
  /// **'Less fat'**
  String get bodyGoalLeaner;

  /// Plan goal.
  ///
  /// In en, this message translates to:
  /// **'More strength'**
  String get bodyGoalStrength;

  /// Plan goal.
  ///
  /// In en, this message translates to:
  /// **'Feel well'**
  String get bodyGoalHealth;

  /// Plan tab, goal Less fat with a low BMI.
  ///
  /// In en, this message translates to:
  /// **'At your weight there’s no need to eat less: calories stay level and the plan aims at strength.'**
  String get bodyGoalLeanEnough;

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'Days a week'**
  String get bodyDaysTitle;

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get bodyEquipmentTitle;

  /// Equipment.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get bodyEquipmentGym;

  /// Equipment.
  ///
  /// In en, this message translates to:
  /// **'Dumbbells'**
  String get bodyEquipmentDumbbells;

  /// Equipment.
  ///
  /// In en, this message translates to:
  /// **'Bands'**
  String get bodyEquipmentBands;

  /// Equipment.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get bodyEquipmentNone;

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'Muscles to push'**
  String get bodyPriorityTitle;

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'The week'**
  String get bodyWeekTitle;

  /// Plan tab, under the week.
  ///
  /// In en, this message translates to:
  /// **'When you hit the top of the range in every set, add weight. In a workout the coach does this for you.'**
  String get bodyWeekProgress;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Full body A'**
  String get bodyDayFullA;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Full body B'**
  String get bodyDayFullB;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Full body C'**
  String get bodyDayFullC;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Upper body A'**
  String get bodyDayUpperA;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Upper body B'**
  String get bodyDayUpperB;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Lower body A'**
  String get bodyDayLowerA;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Lower body B'**
  String get bodyDayLowerB;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Push day'**
  String get bodyDayPush;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Pull day'**
  String get bodyDayPull;

  /// Plan day; also the template’s name.
  ///
  /// In en, this message translates to:
  /// **'Leg day'**
  String get bodyDayLegs;

  /// Sets by reps.
  ///
  /// In en, this message translates to:
  /// **'{sets} × {min}–{max}'**
  String bodyLiftReps(int sets, int min, int max);

  /// Sets with no weight to choose.
  ///
  /// In en, this message translates to:
  /// **'{sets} × near your limit'**
  String bodyLiftToLimit(int sets);

  /// Rest between sets, e.g. "rest 2:00".
  ///
  /// In en, this message translates to:
  /// **'rest {time}'**
  String bodyLiftRest(String time);

  /// Marks an exercise that isn’t in the library yet.
  ///
  /// In en, this message translates to:
  /// **'new'**
  String get bodyLiftNew;

  /// Plan tab button.
  ///
  /// In en, this message translates to:
  /// **'Save as templates'**
  String get bodySavePlan;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Save the week?'**
  String get bodySavePlanTitle;

  /// Dialog text.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 template} other{{count} templates}} will be added to yours. Nothing is replaced.'**
  String bodySavePlanBody(int count);

  /// Dialog text.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exercise isn’t in your library and will be added: {names}.} other{{count} exercises aren’t in your library and will be added: {names}.}}'**
  String bodySavePlanNew(int count, String names);

  /// Checkbox in the dialog that saves the plan, when its days differ from the weekly workout goal.
  ///
  /// In en, this message translates to:
  /// **'Set my weekly goal to {days} workouts (now {goal})'**
  String bodySavePlanGoal(int days, int goal);

  /// SnackBar.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 template saved} other{{count} templates saved}}'**
  String bodyPlanSaved(int count);

  /// Plan tab.
  ///
  /// In en, this message translates to:
  /// **'How much to eat'**
  String get bodyEatTitle;

  /// Under a number.
  ///
  /// In en, this message translates to:
  /// **'kcal a day to start from'**
  String get bodyEatTarget;

  /// Under a number of grams.
  ///
  /// In en, this message translates to:
  /// **'protein a day'**
  String get bodyEatProtein;

  /// Under a number.
  ///
  /// In en, this message translates to:
  /// **'kcal you use, estimated'**
  String get bodyEatUsed;

  /// Plan tab, small print.
  ///
  /// In en, this message translates to:
  /// **'Estimates from the Mifflin-St Jeor formula and {grams} g of protein per kg. With a medical condition, a pregnancy or a difficult relationship with food, leave the numbers alone and talk to a doctor or a dietitian.'**
  String bodyEatNote(String grams);

  /// Plan tab, calories not computable.
  ///
  /// In en, this message translates to:
  /// **'Add your base figure, year of birth, height and weight in the Shape tab to see it.'**
  String get bodyEatIncomplete;

  /// Plan tab, under 18.
  ///
  /// In en, this message translates to:
  /// **'Calorie targets are for adults only.'**
  String get bodyEatMinor;

  /// Title of the macro tracker: energy, protein, carbs, fat.
  ///
  /// In en, this message translates to:
  /// **'Macros'**
  String get macroTitle;

  /// A macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get macroProtein;

  /// A macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get macroCarbs;

  /// A macronutrient.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get macroFat;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Add food'**
  String get macroAdd;

  /// Macro tile on the Body screen, under the kcal; keep it short.
  ///
  /// In en, this message translates to:
  /// **'Protein {grams} g'**
  String macroTileProtein(String grams);

  /// Screen reader: the day so far.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal, {grams} of {target} g of protein'**
  String macroTileValue(String kcal, String grams, String target);

  /// A food or a day in one line.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal · {grams} g protein'**
  String macroSum(String kcal, String grams);

  /// Grams eaten of the day’s target.
  ///
  /// In en, this message translates to:
  /// **'{grams} of {target} g'**
  String macroOf(String grams, String target);

  /// Under the day’s energy.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal left'**
  String macroLeft(String kcal);

  /// Under the day’s energy, past the target.
  ///
  /// In en, this message translates to:
  /// **'{kcal} kcal over'**
  String macroOver(String kcal);

  /// Card with the day’s foods.
  ///
  /// In en, this message translates to:
  /// **'What you ate'**
  String get macroEaten;

  /// Card with the day’s foods, empty.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged for this day.'**
  String get macroEmpty;

  /// Under a week of bars.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day logged: {kcal} kcal, {grams} g of protein.} other{Average of the {days} days logged: {kcal} kcal, {grams} g of protein.}}'**
  String macroWeekAverage(int days, String kcal, String grams);

  /// Under a week of bars.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged this week.'**
  String get macroWeekEmpty;

  /// Tooltip of an arrow.
  ///
  /// In en, this message translates to:
  /// **'Week before'**
  String get macroWeekBefore;

  /// Tooltip of an arrow.
  ///
  /// In en, this message translates to:
  /// **'Week after'**
  String get macroWeekAfter;

  /// Screen reader: a day’s bar.
  ///
  /// In en, this message translates to:
  /// **'{day}: {kcal} kcal'**
  String macroDayValue(String day, String kcal);

  /// Sheet title and button.
  ///
  /// In en, this message translates to:
  /// **'Daily targets'**
  String get macroTargets;

  /// Daily targets sheet.
  ///
  /// In en, this message translates to:
  /// **'Carbs take what protein and fat leave.'**
  String get macroTargetsHint;

  /// Daily targets sheet, worked out while typing.
  ///
  /// In en, this message translates to:
  /// **'Carbs: {grams} g'**
  String macroTargetsCarbs(String grams);

  /// Daily targets sheet, error under the kcal.
  ///
  /// In en, this message translates to:
  /// **'Protein and fat alone are more than this.'**
  String get macroTargetsTooMuch;

  /// Daily targets sheet: forget the lifter’s own.
  ///
  /// In en, this message translates to:
  /// **'Use the suggested ones'**
  String get macroTargetsSuggested;

  /// Small print.
  ///
  /// In en, this message translates to:
  /// **'These targets are your own.'**
  String get macroTargetsOwn;

  /// Plan tab, under a number, when the lifter set their own.
  ///
  /// In en, this message translates to:
  /// **'kcal a day, your target'**
  String get macroTargetsKcal;

  /// Macro tracker without targets.
  ///
  /// In en, this message translates to:
  /// **'For suggested targets, add your base figure, year of birth, height and weight in the Shape tab. Or set your own.'**
  String get macroTargetsMissing;

  /// Search field.
  ///
  /// In en, this message translates to:
  /// **'Search a food'**
  String get foodSearch;

  /// Heading in the food list.
  ///
  /// In en, this message translates to:
  /// **'Eaten lately'**
  String get foodLately;

  /// Heading in the food list.
  ///
  /// In en, this message translates to:
  /// **'Your foods'**
  String get foodOwn;

  /// Heading in the food list.
  ///
  /// In en, this message translates to:
  /// **'Common foods'**
  String get foodCommon;

  /// Button and sheet title.
  ///
  /// In en, this message translates to:
  /// **'New food'**
  String get foodNew;

  /// Button, sheet title and the name of what is logged without one.
  ///
  /// In en, this message translates to:
  /// **'Only numbers'**
  String get foodNumbers;

  /// Sheet to log numbers without a food.
  ///
  /// In en, this message translates to:
  /// **'For a meal you can’t weigh: what you know is enough.'**
  String get foodNumbersHint;

  /// Food search without results.
  ///
  /// In en, this message translates to:
  /// **'No food with this name. Add it with “New food”: the numbers are on its label.'**
  String get foodNoMatch;

  /// Tooltip of the plus beside a food.
  ///
  /// In en, this message translates to:
  /// **'Add {food}'**
  String foodAddThis(String food);

  /// Message with Undo.
  ///
  /// In en, this message translates to:
  /// **'{food}: removed'**
  String foodRemoved(String food);

  /// An amount of food.
  ///
  /// In en, this message translates to:
  /// **'{amount} g'**
  String foodGrams(String amount);

  /// An amount of food; amount is the count as text, e.g. 1.5.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{amount} portion} other{{amount} portions}}'**
  String foodPortions(num count, String amount);

  /// After the field for the amount.
  ///
  /// In en, this message translates to:
  /// **'portions'**
  String get foodPortionUnit;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get foodAmount;

  /// Tooltip of the minus beside the amount.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get foodLess;

  /// Tooltip of the plus beside the amount.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get foodMore;

  /// Under the amount of a food that comes in pieces.
  ///
  /// In en, this message translates to:
  /// **'One is about {grams} g.'**
  String foodPiece(String grams);

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get foodNameField;

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get foodNameOptional;

  /// Error under the name.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get foodNameMissing;

  /// What the numbers of a food refer to.
  ///
  /// In en, this message translates to:
  /// **'For 100 g or ml'**
  String get foodPer100;

  /// What the numbers of a food refer to.
  ///
  /// In en, this message translates to:
  /// **'For a portion'**
  String get foodPerPortion;

  /// Under the kcal field; left empty, this is used.
  ///
  /// In en, this message translates to:
  /// **'≈ {kcal} from the macros'**
  String foodKcalFromMacros(String kcal);

  /// Error: protein, carbs and fat add up to too much.
  ///
  /// In en, this message translates to:
  /// **'Over 100 g in 100 g'**
  String get foodTooMuch;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Edit this food'**
  String get foodEdit;

  /// Small print under the food list.
  ///
  /// In en, this message translates to:
  /// **'Values of common foods: USDA FoodData Central. Carbs are without fibre, as on European labels.'**
  String get foodSource;

  /// The common foods, as key=name separated by |. Written by tool/foods/make_foods.py: change tool/foods/foods.csv.
  ///
  /// In en, this message translates to:
  /// **'chickenBreastRaw=Chicken breast, raw|chickenBreastCooked=Chicken breast, cooked|chickenThighRaw=Chicken thigh, skinless, raw|chickenThighCooked=Chicken thigh, skinless, cooked|chickenDrumstickRaw=Chicken drumstick, skinless, raw|chickenLiverRaw=Chicken liver, raw|turkeyBreastRaw=Turkey breast, raw|turkeyBreastCooked=Turkey breast, cooked|turkeySliced=Turkey breast, sliced|beefMince5Raw=Ground beef 5% fat, raw|beefMince10Raw=Ground beef 10% fat, raw|beefMince15Raw=Ground beef 15% fat, raw|beefMince10Cooked=Ground beef 10% fat, cooked|beefSteakRaw=Beef steak, lean, raw|beefSteakCooked=Beef steak, lean, cooked|beefFilletRaw=Beef fillet, raw|beefLiverRaw=Beef liver, raw|vealRaw=Veal, lean, raw|porkLoinRaw=Pork loin, lean, raw|porkLoinCooked=Pork loin, lean, cooked|porkFilletRaw=Pork fillet, raw|lambRaw=Lamb, lean, raw|horseRaw=Horse meat, raw|rabbitRaw=Rabbit, raw|sausageRaw=Pork sausage, raw|hotDog=Hot dog sausage|hamCooked=Cooked ham|driedBeef=Bresaola, dried beef|salami=Salami|mortadella=Mortadella|baconCooked=Bacon, cooked|salmonRaw=Salmon, raw|salmonCooked=Salmon, cooked|salmonSmoked=Smoked salmon|tunaWater=Tuna in water, drained|tunaOil=Tuna in oil, drained|tunaRaw=Tuna steak, raw|codRaw=Cod, raw|codCooked=Cod, cooked|seaBassRaw=Sea bass, raw|troutRaw=Trout, raw|swordfishRaw=Swordfish, raw|tilapiaRaw=Tilapia, raw|mackerelRaw=Mackerel, raw|sardinesOil=Sardines in oil, drained|anchoviesOil=Anchovies in oil, drained|prawnsRaw=Shrimp, prawns, raw|squidRaw=Squid, raw|octopusRaw=Octopus, raw|musselsRaw=Mussels, raw|fishFingers=Fish sticks, cooked|egg=Egg|eggWhite=Egg white|eggYolk=Egg yolk|milkWhole=Whole milk|milkSemi=Semi-skimmed milk|milkSkimmed=Skimmed milk|yogurtGreek0=Greek yogurt 0% fat|yogurtGreek5=Greek yogurt 5% fat|yogurtWhole=Whole milk yogurt|yogurtLow=Low-fat yogurt|yogurtFruit=Fruit yogurt, low-fat|kefir=Kefir|cottageCheese=Cottage cheese|ricotta=Ricotta|mozzarella=Mozzarella|parmesan=Parmesan|pecorino=Pecorino|feta=Feta|gouda=Gouda|cheddar=Cheddar|swissCheese=Swiss cheese|provolone=Provolone|fontina=Fontina|brie=Brie|blueCheese=Blue cheese|goatCheese=Goat cheese, soft|creamCheese=Cream cheese|cream=Whipping cream|butter=Butter|wheyProtein=Whey protein powder|soyProtein=Soy protein isolate|tofu=Tofu|tempeh=Tempeh|soyMilk=Soy drink, unsweetened|almondMilk=Almond drink, unsweetened|riceRaw=White rice, raw|riceCooked=White rice, cooked|riceBrownRaw=Brown rice, raw|riceBrownCooked=Brown rice, cooked|pastaRaw=Pasta, dry|pastaCooked=Pasta, cooked|pastaWholeRaw=Whole wheat pasta, dry|pastaWholeCooked=Whole wheat pasta, cooked|eggPastaRaw=Egg noodles, dry|riceNoodlesCooked=Rice noodles, cooked|couscousRaw=Couscous, dry|couscousCooked=Couscous, cooked|bulgurRaw=Bulgur, dry|quinoaRaw=Quinoa, raw|quinoaCooked=Quinoa, cooked|barleyRaw=Pearl barley, raw|speltRaw=Spelt, raw|cornmeal=Cornmeal, dry|oats=Oats|cornFlakes=Corn flakes|granola=Granola|flourWhite=White flour|flourWhole=Whole wheat flour|breadWhite=White bread|breadWhole=Whole wheat bread|breadRye=Rye bread|pita=Pita bread|focaccia=Focaccia|tortillaWheat=Wheat tortilla|rusks=Rusks|breadsticks=Breadsticks|crackers=Crackers|riceCakes=Rice cake|pizza=Pizza with cheese|potatoRaw=Potatoes, raw|potatoBoiled=Potatoes, boiled|potatoBaked=Potatoes, baked|fries=French fries, chips|sweetPotatoRaw=Sweet potato, raw|sweetPotatoCooked=Sweet potato, baked|lentilsRaw=Lentils, dry|lentilsCooked=Lentils, cooked|chickpeasRaw=Chickpeas, dry|chickpeasTin=Chickpeas, canned, drained|beansTin=Kidney beans, canned, drained|blackBeansCooked=Black beans, cooked|peasFrozen=Peas, frozen|broadBeans=Broad beans, fresh|edamame=Edamame|lupins=Lupin beans, cooked|hummus=Hummus|apple=Apple|banana=Banana|orange=Orange|tangerine=Tangerine, mandarin|pear=Pear|peach=Peach|kiwi=Kiwi|apricot=Apricot|plum=Plum|strawberries=Strawberries|blueberries=Blueberries|raspberries=Raspberries|cherries=Cherries|grapes=Grapes|pineapple=Pineapple|mango=Mango|melon=Melon|watermelon=Watermelon|persimmon=Persimmon|pomegranate=Pomegranate|avocado=Avocado|dates=Medjool date|raisins=Raisins|figsDried=Dried figs|apricotsDried=Dried apricots|orangeJuice=Orange juice|appleJuice=Apple juice|tomato=Tomatoes|tomatoPassata=Tomato passata|tomatoesTin=Canned tomatoes|courgette=Zucchini, courgette|carrot=Carrots|broccoli=Broccoli|cauliflower=Cauliflower|cabbage=Cabbage|sprouts=Brussels sprouts|kale=Kale|spinach=Spinach|chard=Swiss chard|lettuce=Lettuce|rocket=Rocket, arugula|radicchio=Radicchio|pepper=Peppers|aubergine=Eggplant, aubergine|cucumber=Cucumber|fennel=Fennel|celery=Celery|onion=Onion|mushrooms=Mushrooms|asparagus=Asparagus|greenBeans=Green beans|artichoke=Artichokes|pumpkin=Pumpkin|beetroot=Beets, cooked|sweetcorn=Sweet corn, canned|almonds=Almonds|walnuts=Walnuts|hazelnuts=Hazelnuts|cashews=Cashews|pistachios=Pistachios|peanuts=Peanuts, roasted|pineNuts=Pine nuts|peanutButter=Peanut butter|almondButter=Almond butter|chia=Chia seeds|flax=Flax seeds|sunflowerSeeds=Sunflower seeds|pumpkinSeeds=Pumpkin seeds|oliveOil=Olive oil|seedOil=Sunflower oil|coconutOil=Coconut oil|olives=Green olives|mayonnaise=Mayonnaise|ketchup=Ketchup|pesto=Basil pesto|soySauce=Soy sauce|honey=Honey|sugar=Sugar|jam=Jam|hazelnutSpread=Chocolate hazelnut spread|chocolateDark=Dark chocolate 70–85%|chocolateMilk=Milk chocolate|biscuits=Plain cookies, biscuits|croissant=Croissant|spongeCake=Sponge cake|iceCream=Vanilla ice cream|granolaBar=Cereal bar|crisps=Potato chips, crisps|popcorn=Popcorn, plain|cola=Cola|energyDrink=Energy drink|beer=Beer|wineRed=Red wine|wineWhite=White wine|espresso=Espresso, no sugar'**
  String get foodNames;

  /// Progress tab heading, e.g. "−2.4 kg since 5 Oct".
  ///
  /// In en, this message translates to:
  /// **'{change} since {date}'**
  String bodyProgressSince(String change, String date);

  /// Progress tab heading.
  ///
  /// In en, this message translates to:
  /// **'Steady weight since {date}'**
  String bodyProgressSteady(String date);

  /// Progress tab heading without weigh-ins.
  ///
  /// In en, this message translates to:
  /// **'Your progress'**
  String get bodyProgressTitle;

  /// Progress tab, too few weigh-ins.
  ///
  /// In en, this message translates to:
  /// **'Log your weight once a week and the curve appears here.'**
  String get bodyWeightEmpty;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Last five weeks'**
  String get bodyFiveWeeks;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Each square is a day: the brighter it is, the more sets you did.'**
  String get bodyFiveWeeksHint;

  /// Tooltip of a day.
  ///
  /// In en, this message translates to:
  /// **'{date}: {count, plural, =0{no sets} =1{1 set} other{{count} sets}}'**
  String bodyDaySets(String date, int count);

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Sets per muscle, last 7 days'**
  String get bodySetsPerMuscle;

  /// Progress tab.
  ///
  /// In en, this message translates to:
  /// **'A set counts for every muscle its exercise lists. Tap one to learn about it.'**
  String get bodySetsPerMuscleHint;

  /// Progress tab table.
  ///
  /// In en, this message translates to:
  /// **'Logged measurements'**
  String get bodyMeasuresTitle;

  /// Table column.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get bodyMeasuresDate;

  /// Progress tab table.
  ///
  /// In en, this message translates to:
  /// **'Nothing measured yet.'**
  String get bodyMeasuresEmpty;

  /// Photos tab heading.
  ///
  /// In en, this message translates to:
  /// **'From photos to figure'**
  String get bodyPhotosTitle;

  /// Photos tab.
  ///
  /// In en, this message translates to:
  /// **'Add one photo from the front and one from the side, put the points on the edges of your body, and PlateLog works out the girths.'**
  String get bodyPhotosIntro;

  /// Photos tab, privacy note.
  ///
  /// In en, this message translates to:
  /// **'Photos stay in this app on this phone. They are never uploaded, and no backup contains them. They leave the app only in an encrypted archive that you make yourself. Uninstalling PlateLog deletes them.'**
  String get bodyPhotosPrivate;

  /// Photos tab: card about moving the body photos.
  ///
  /// In en, this message translates to:
  /// **'To another phone'**
  String get photoArchiveTitle;

  /// In that card.
  ///
  /// In en, this message translates to:
  /// **'Put all your photos and their points in one encrypted file, and bring it in on the other phone. Nothing that is already there is changed.'**
  String get photoArchiveBody;

  /// Button, and title of the dialog that asks for the passphrase.
  ///
  /// In en, this message translates to:
  /// **'Make an archive'**
  String get photoArchiveMake;

  /// Button: add the photos of an archive.
  ///
  /// In en, this message translates to:
  /// **'Add from an archive'**
  String get photoArchiveBring;

  /// In the dialog that asks for the passphrase of an archive.
  ///
  /// In en, this message translates to:
  /// **'You need the passphrase to open the archive on the other phone. Nobody can recover it.\n\nThe file goes to Download/PlateLog. Delete it once your photos have arrived.'**
  String get photoArchiveMakeBody;

  /// After an archive was made.
  ///
  /// In en, this message translates to:
  /// **'Your photos are in an encrypted file:\n{location}'**
  String photoArchiveMade(String location);

  /// After an archive was brought in.
  ///
  /// In en, this message translates to:
  /// **'{added, plural, =0{No new photos} =1{1 photo added} other{{added} photos added}}{known, plural, =0{.} =1{, 1 was here already.} other{, {known} were here already.}}'**
  String photoArchiveIn(int added, int known);

  /// Error when bringing in an archive.
  ///
  /// In en, this message translates to:
  /// **'This isn’t an archive of photos from PlateLog.'**
  String get photoArchiveNotOurs;

  /// Error when bringing in an archive.
  ///
  /// In en, this message translates to:
  /// **'This is a backup, not photos. Restore it in Settings → Restore from backup.'**
  String get photoArchiveIsBackup;

  /// Error when bringing in an archive.
  ///
  /// In en, this message translates to:
  /// **'The archive is damaged. No photo was added.'**
  String get photoArchiveDamaged;

  /// Error when making an archive.
  ///
  /// In en, this message translates to:
  /// **'The archive doesn’t read back as it was written. Your photos are all still here: try again.'**
  String get photoArchiveNotWritten;

  /// Photos tab: how to take them.
  ///
  /// In en, this message translates to:
  /// **'Phone at navel height, 2.5 to 3 metres away, whole body in the picture, fitted clothes, arms slightly away from your sides.'**
  String get bodyPhotosTips;

  /// Photos tab, under 18.
  ///
  /// In en, this message translates to:
  /// **'Body photos are for adults only. The figure and the workouts work from the measurements all the same.'**
  String get bodyPhotosMinor;

  /// A photo’s view.
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get bodyPhotoFront;

  /// A photo’s view.
  ///
  /// In en, this message translates to:
  /// **'Side'**
  String get bodyPhotoSide;

  /// A photo’s view.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get bodyPhotoBack;

  /// Under Front and Side when adding a photo.
  ///
  /// In en, this message translates to:
  /// **'for the girths'**
  String get bodyPhotoForMeasures;

  /// Under Back when adding a photo.
  ///
  /// In en, this message translates to:
  /// **'to compare'**
  String get bodyPhotoForCompare;

  /// Source of a photo.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get bodyPhotoCamera;

  /// Source of a photo.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get bodyPhotoGallery;

  /// SnackBar.
  ///
  /// In en, this message translates to:
  /// **'This picture can’t be opened. Try a JPG or a PNG.'**
  String get bodyPhotoFailed;

  /// While a photo is imported.
  ///
  /// In en, this message translates to:
  /// **'Preparing the photo…'**
  String get bodyPhotoSaving;

  /// Photo editor, front.
  ///
  /// In en, this message translates to:
  /// **'Drag each point onto the edge of your body. Head and feet give the scale; then shoulders, chest, waist and hips.'**
  String get bodyPhotoEditFront;

  /// Photo editor, side.
  ///
  /// In en, this message translates to:
  /// **'Drag each point onto the edge of your body. Head and feet give the scale; then chest, waist and hips.'**
  String get bodyPhotoEditSide;

  /// Photo editor, back.
  ///
  /// In en, this message translates to:
  /// **'Drag each point onto the edge of your body. Head and feet give the scale; then shoulders and hips.'**
  String get bodyPhotoEditBack;

  /// Photo editor, front: above how wide the chest, waist and hips are in the photo.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get bodyPhotoWidths;

  /// Photo editor, side: above how deep the chest, waist and hips are in the photo.
  ///
  /// In en, this message translates to:
  /// **'Depth'**
  String get bodyPhotoDepths;

  /// Photo editor and result.
  ///
  /// In en, this message translates to:
  /// **'Add your height in the Shape tab to turn the photo into measurements.'**
  String get bodyPhotoNeedsHeight;

  /// Photo editor; each value is one of the bodyTilt strings.
  ///
  /// In en, this message translates to:
  /// **'Shoulders {shoulders}, hips {hips}. A few degrees are common and depend on the pose too.'**
  String bodyPhotoTilt(String shoulders, String hips);

  /// Shoulders or hips, in a photo.
  ///
  /// In en, this message translates to:
  /// **'level'**
  String get bodyTiltLevel;

  /// Shoulders or hips, in a photo.
  ///
  /// In en, this message translates to:
  /// **'{degrees}° higher on the left of the photo'**
  String bodyTiltLeft(String degrees);

  /// Shoulders or hips, in a photo.
  ///
  /// In en, this message translates to:
  /// **'{degrees}° higher on the right of the photo'**
  String bodyTiltRight(String degrees);

  /// A point in the photo editor.
  ///
  /// In en, this message translates to:
  /// **'Top of the head'**
  String get bodyPointHead;

  /// A point in the photo editor.
  ///
  /// In en, this message translates to:
  /// **'Soles of the feet'**
  String get bodyPointFeet;

  /// A point in the photo editor.
  ///
  /// In en, this message translates to:
  /// **'Shoulders'**
  String get bodyPointShoulders;

  /// A point in the photo editor, for a screen reader: which side of the picture.
  ///
  /// In en, this message translates to:
  /// **'{name}, left edge'**
  String bodyPointLeft(String name);

  /// A point in the photo editor, for a screen reader: which side of the picture.
  ///
  /// In en, this message translates to:
  /// **'{name}, right edge'**
  String bodyPointRight(String name);

  /// Photo editor.
  ///
  /// In en, this message translates to:
  /// **'Delete photo'**
  String get bodyPhotoDelete;

  /// Dialog.
  ///
  /// In en, this message translates to:
  /// **'This photo is deleted for good.'**
  String get bodyPhotoDeleteBody;

  /// Photos tab.
  ///
  /// In en, this message translates to:
  /// **'Delete all photos'**
  String get bodyPhotoDeleteAll;

  /// Dialog.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo is} other{{count} photos are}} deleted for good. No backup contains them.'**
  String bodyPhotoDeleteAllBody(int count);

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Girths from your photos'**
  String get bodyPhotoResult;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'From the front and side photos.'**
  String get bodyPhotoResultBoth;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Without a side photo the depth is assumed: add one for a better result.'**
  String get bodyPhotoResultFront;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Clothes, perspective and points out of place can move the result by 5 to 10 cm. Check it with a tape.'**
  String get bodyPhotoResultNote;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'At least one of these can’t be right. Open the photo again and check that the points are on the edges of your body.'**
  String get bodyPhotoImplausible;

  /// Photos tab button: logs the girths.
  ///
  /// In en, this message translates to:
  /// **'Use them for the figure'**
  String get bodyPhotoUse;

  /// Note stored with a measurement worked out from photos.
  ///
  /// In en, this message translates to:
  /// **'From photos'**
  String get bodyPhotoUseNote;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Your photos'**
  String get bodyPhotoMine;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Before and after'**
  String get bodyPhotoCompare;

  /// Photos tab card.
  ///
  /// In en, this message translates to:
  /// **'Drag across the picture. Both are lined up at the head and the feet.'**
  String get bodyPhotoCompareHint;

  /// Added to the Clear all data dialog when there are photos.
  ///
  /// In en, this message translates to:
  /// **'Body photos are not touched: delete them from Body → Photos.'**
  String get bodyClearKeepsPhotos;

  /// History: the list could not be read. A Retry button is next to it.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your workouts.'**
  String get historyLoadError;

  /// Home greeting while the lifter has not typed a name.
  ///
  /// In en, this message translates to:
  /// **'Welcome back!'**
  String get homeWelcomeUnnamed;

  /// In the weight chart's legend and tooltip: the smoothed weight.
  ///
  /// In en, this message translates to:
  /// **'Trend'**
  String get bodyTrend;

  /// In the weight chart's legend and tooltip: the weigh-ins themselves.
  ///
  /// In en, this message translates to:
  /// **'Weighed'**
  String get bodyWeighed;

  /// Under the weight chart.
  ///
  /// In en, this message translates to:
  /// **'The line leaves out the daily ups and downs of water and food.'**
  String get bodyTrendHint;

  /// How fast the weight changes, e.g. "−0.4 kg a week (−0.5%)".
  ///
  /// In en, this message translates to:
  /// **'{change} a week ({percent}%)'**
  String bodyRate(String change, String percent);

  /// Instead of the weekly pace, when there are too few weigh-ins.
  ///
  /// In en, this message translates to:
  /// **'For your weekly pace: four weigh-ins or more in the last three weeks, at least ten days apart from first to last.'**
  String get bodyRateNeeds;

  /// The weekly change of weight suits the goal, e.g. "Less fat".
  ///
  /// In en, this message translates to:
  /// **'A good pace for “{goal}”.'**
  String bodyPaceGood(String goal);

  /// The weekly change of weight is outside what suits the goal. low and high carry their sign.
  ///
  /// In en, this message translates to:
  /// **'For “{goal}”, between {low}% and {high}% a week works best.'**
  String bodyPaceZone(String goal, String low, String high);

  /// The lifter loses weight too fast.
  ///
  /// In en, this message translates to:
  /// **'Over 1% a week, muscle goes with the fat: eat a little more.'**
  String get bodyPaceFast;

  /// Under a body fat percentage worked out from the waist and the height only.
  ///
  /// In en, this message translates to:
  /// **'body fat, from the waist'**
  String get bodyFatWaist;

  /// A ratio.
  ///
  /// In en, this message translates to:
  /// **'waist ÷ hips'**
  String get bodyWaistToHips;

  /// Under a weight in kg: how much of the body is fat.
  ///
  /// In en, this message translates to:
  /// **'fat'**
  String get bodyFatMass;

  /// Under a weight in kg: everything but the fat.
  ///
  /// In en, this message translates to:
  /// **'fat-free'**
  String get bodyLeanMass;

  /// Under the fat-free mass index.
  ///
  /// In en, this message translates to:
  /// **'fat-free index (FFMI)'**
  String get bodyLeanIndex;

  /// Reading of a waist to height ratio of 0.6 or more.
  ///
  /// In en, this message translates to:
  /// **'Your waist is over six tenths of your height, the range doctors call high. It is worth a check-up, and even a few centimetres less count.'**
  String get bodyReadWaistHigh;

  /// For a woman whose waist, at its narrowest, is just under half her height.
  ///
  /// In en, this message translates to:
  /// **'Doctors measure it halfway between ribs and hips, a few centimetres more than your narrowest point: there it may be over half.'**
  String get bodyReadWaistSite;

  /// Left and right arm or thigh, and how much more or less the right one is, e.g. "L 36.2 · R 36.8 cm (+1.7%)".
  ///
  /// In en, this message translates to:
  /// **'L {left} · R {right} {unit} ({percent}%)'**
  String bodySides(String left, String right, String unit, String percent);

  /// Under the difference between a left and a right girth.
  ///
  /// In en, this message translates to:
  /// **'Up to half a centimetre can be the tape itself.'**
  String get bodySidesHint;

  /// Title of a chart card.
  ///
  /// In en, this message translates to:
  /// **'Girths over time'**
  String get bodyGirthsTitle;

  /// In the chart card of a girth with fewer than two values.
  ///
  /// In en, this message translates to:
  /// **'Measured on two different days, it becomes a curve here.'**
  String get bodyGirthsEmpty;

  /// Choice of the girth chart: left and right arm.
  ///
  /// In en, this message translates to:
  /// **'Arms'**
  String get bodyArms;

  /// Choice of the girth chart: left and right thigh.
  ///
  /// In en, this message translates to:
  /// **'Thighs'**
  String get bodyThighs;

  /// Choice of the girth chart.
  ///
  /// In en, this message translates to:
  /// **'Fat-free mass'**
  String get bodyLeanChoice;

  /// How far back a chart goes.
  ///
  /// In en, this message translates to:
  /// **'12 weeks'**
  String get bodyRange12Weeks;

  /// How far back a chart goes.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get bodyRangeYear;

  /// How far back a chart goes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get bodyRangeAll;

  /// A chart in words, for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'{name}: {first} on {from}, {last} on {to}'**
  String bodyChartSummary(
    String name,
    String first,
    String from,
    String last,
    String to,
  );

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 habit entry without its habit} other{{count} habit entries without their habit}}'**
  String healthFindHabitLog(int count);

  /// System health screen: data check finding.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 food of a saved meal that is gone} other{{count} foods of saved meals that are gone}}'**
  String healthFindMealItem(int count);

  /// Title of the habits card and screen.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get habitsTitle;

  /// Button that opens the habits screen.
  ///
  /// In en, this message translates to:
  /// **'Manage habits'**
  String get habitsManage;

  /// Title of the list of habits in use.
  ///
  /// In en, this message translates to:
  /// **'Your habits'**
  String get habitsYours;

  /// Title of the list of habits taken off the list.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get habitsRemoved;

  /// In the habits card, when all habits are shown beside the 3D figure.
  ///
  /// In en, this message translates to:
  /// **'Your habits are beside the figure. Go back a day to fill in what you forgot, or add another one.'**
  String get habitsNoMore;

  /// Under the list of habits in use.
  ///
  /// In en, this message translates to:
  /// **'Every habit here counts the same in the day’s score, with protein.'**
  String get habitsScoreNote;

  /// Button and title.
  ///
  /// In en, this message translates to:
  /// **'Add a habit'**
  String get habitAdd;

  /// Button that makes a new habit, and the title of its form.
  ///
  /// In en, this message translates to:
  /// **'One of your own'**
  String get habitNew;

  /// Button that opens a habit's form.
  ///
  /// In en, this message translates to:
  /// **'Habit settings'**
  String get habitSettings;

  /// Button beside a removed habit.
  ///
  /// In en, this message translates to:
  /// **'Put it back'**
  String get habitRestore;

  /// Button in a habit's form. What was logged stays.
  ///
  /// In en, this message translates to:
  /// **'Take it off the list'**
  String get habitRemove;

  /// Snackbar after removing a habit.
  ///
  /// In en, this message translates to:
  /// **'{habit}: off the list. What you logged is kept.'**
  String habitRemoved(String habit);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{habit}”?'**
  String habitDeleteTitle(String habit);

  /// Dialog text when deleting a habit for good.
  ///
  /// In en, this message translates to:
  /// **'Every day you logged of it is deleted too.'**
  String get habitDeleteBody;

  /// A habit.
  ///
  /// In en, this message translates to:
  /// **'Creatine'**
  String get habitCreatine;

  /// A habit: minutes of mobility or stretching.
  ///
  /// In en, this message translates to:
  /// **'Mobility'**
  String get habitMobility;

  /// A habit: minutes outside in daylight.
  ///
  /// In en, this message translates to:
  /// **'Daylight'**
  String get habitOutdoors;

  /// A habit.
  ///
  /// In en, this message translates to:
  /// **'No alcohol'**
  String get habitNoAlcohol;

  /// A habit: no caffeine in the hours before bed.
  ///
  /// In en, this message translates to:
  /// **'No late caffeine'**
  String get habitCaffeine;

  /// A habit: stepping on the scale.
  ///
  /// In en, this message translates to:
  /// **'Weigh-in'**
  String get habitWeighIn;

  /// Under the creatine habit.
  ///
  /// In en, this message translates to:
  /// **'3 to 5 g a day, at any time: what counts is every day. With kidney problems, ask a doctor first.'**
  String get habitCreatineHint;

  /// Under the caffeine habit.
  ///
  /// In en, this message translates to:
  /// **'None in the eight hours before bed.'**
  String get habitCaffeineHint;

  /// Under the weigh-in habit.
  ///
  /// In en, this message translates to:
  /// **'Ticks itself when you log your weight.'**
  String get habitWeighInHint;

  /// Under the sleep habit.
  ///
  /// In en, this message translates to:
  /// **'Last night’s sleep goes on the day you woke up.'**
  String get habitSleepHint;

  /// Under the sleep target, in hours.
  ///
  /// In en, this message translates to:
  /// **'Adults need at least 7 hours.'**
  String get habitSleepFloor;

  /// A habit that is done for the day.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get habitDone;

  /// A habit that isn't done yet today.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get habitNotDone;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Mark as done'**
  String get habitMarkDone;

  /// Tooltip of a habit's tick.
  ///
  /// In en, this message translates to:
  /// **'{habit}: done or not'**
  String habitToggle(String habit);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Day before'**
  String get habitDayBefore;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Day after'**
  String get habitDayAfter;

  /// Label of the field with a habit's amount for the day.
  ///
  /// In en, this message translates to:
  /// **'Target: {amount}'**
  String habitTargetOf(String amount);

  /// How often a habit was done since Monday, against its goal.
  ///
  /// In en, this message translates to:
  /// **'{goal, plural, =1{{done} of 1 day this week} other{{done} of {goal} days this week}}'**
  String habitThisWeek(int done, int goal);

  /// How often a habit was done lately.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{{done} of 1 day ({percent}%)} other{{done} of the last {days} days ({percent}%)}}'**
  String habitLastDays(int done, int days, int percent);

  /// Why there is no streak.
  ///
  /// In en, this message translates to:
  /// **'A missed day doesn’t undo a habit: what counts is how often you come back to it.'**
  String get habitNoStreak;

  /// Label of the field with a habit's daily target.
  ///
  /// In en, this message translates to:
  /// **'A day'**
  String get habitTarget;

  /// Label of the field with a habit's unit, e.g. "pages".
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get habitUnit;

  /// Label of the field with how much the plus button adds.
  ///
  /// In en, this message translates to:
  /// **'A tap adds'**
  String get habitStep;

  /// Button that fills in the suggested target.
  ///
  /// In en, this message translates to:
  /// **'Suggested: {amount}'**
  String habitSuggested(String amount);

  /// Label over 1 to 7.
  ///
  /// In en, this message translates to:
  /// **'Days a week'**
  String get habitDaysAWeek;

  /// Under the choice of days a week.
  ///
  /// In en, this message translates to:
  /// **'Leave yourself a free day: a goal with some slack is kept for longer.'**
  String get habitDaysHint;

  /// Label of the field with the moment a habit is done.
  ///
  /// In en, this message translates to:
  /// **'When (optional)'**
  String get habitCue;

  /// Example in the field with the moment a habit is done.
  ///
  /// In en, this message translates to:
  /// **'After breakfast'**
  String get habitCueHint;

  /// Switch: show the habit on the Body screen's stage.
  ///
  /// In en, this message translates to:
  /// **'Beside the figure'**
  String get habitPinned;

  /// Under the switch.
  ///
  /// In en, this message translates to:
  /// **'Three fit. The others are in the card below it.'**
  String get habitPinnedBody;

  /// In a list, after the target of a habit.
  ///
  /// In en, this message translates to:
  /// **'beside the figure'**
  String get habitBesideFigure;

  /// Kind of a new habit.
  ///
  /// In en, this message translates to:
  /// **'Done or not'**
  String get habitKindCheck;

  /// Kind of a new habit.
  ///
  /// In en, this message translates to:
  /// **'An amount'**
  String get habitKindCount;

  /// A habit's target.
  ///
  /// In en, this message translates to:
  /// **'{amount} a day'**
  String habitADay(String amount);

  /// A habit's goal.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day a week} other{{days} days a week}}'**
  String habitAWeek(int days);

  /// Setting: a notification in the evening.
  ///
  /// In en, this message translates to:
  /// **'Evening check on habits'**
  String get habitReminder;

  /// Habit reminder title.
  ///
  /// In en, this message translates to:
  /// **'How did today go?'**
  String get notifHabitsTitle;

  /// Habit reminder body.
  ///
  /// In en, this message translates to:
  /// **'A minute to fill in your habits.'**
  String get notifHabitsBody;

  /// Unit to count water in.
  ///
  /// In en, this message translates to:
  /// **'Glasses'**
  String get waterGlasses;

  /// Unit to count water in.
  ///
  /// In en, this message translates to:
  /// **'Litres'**
  String get waterLitres;

  /// Label of the field with the size of a glass, in ml.
  ///
  /// In en, this message translates to:
  /// **'Your glass'**
  String get waterGlassSize;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Half a litre more on training days'**
  String get waterTraining;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Show the day’s score'**
  String get scoreShow;

  /// Under the switch.
  ///
  /// In en, this message translates to:
  /// **'Points out of 100, here and on Home'**
  String get scoreShowBody;

  /// A part of the day's score.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get scoreSets;

  /// Under Habits in the parts of the day's score.
  ///
  /// In en, this message translates to:
  /// **'All worth the same'**
  String get scoreHabitsEach;

  /// A habit counts in full today without being done.
  ///
  /// In en, this message translates to:
  /// **'This week’s goal is reached: today is free'**
  String get scoreWeekDone;

  /// Title of the feeling card for a day before, e.g. "How did you feel? Yesterday".
  ///
  /// In en, this message translates to:
  /// **'How did you feel? {day}'**
  String bodyFeelTitleOn(String day);

  /// A meal of the day.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get mealBreakfast;

  /// A meal of the day.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get mealLunch;

  /// A meal of the day.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get mealDinner;

  /// A meal of the day.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get mealSnacks;

  /// Title of the foods logged without a meal.
  ///
  /// In en, this message translates to:
  /// **'Without a meal'**
  String get mealOther;

  /// Button beside a meal's name.
  ///
  /// In en, this message translates to:
  /// **'Add to: {meal}'**
  String mealAddTo(String meal);

  /// Button and title: keep these foods together to log them again.
  ///
  /// In en, this message translates to:
  /// **'Save as a meal'**
  String get mealSave;

  /// Under the title when saving a meal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 food} other{{count} foods}} to log again with one tap.'**
  String mealSaveHint(int count);

  /// Snackbar after saving a meal.
  ///
  /// In en, this message translates to:
  /// **'{meal}: saved. You find it when you add food.'**
  String mealSaved(String meal);

  /// Title of the saved meals in the food list.
  ///
  /// In en, this message translates to:
  /// **'Your meals'**
  String get mealsSaved;

  /// Under a saved meal's name.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 food} other{{count} foods}}'**
  String mealFoods(int count);

  /// Snackbar after logging a saved meal or copying a day.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 food added} other{{count} foods added}}'**
  String mealLogged(int count);

  /// Tooltip of the menu that copies foods.
  ///
  /// In en, this message translates to:
  /// **'Copy from the day before'**
  String get mealCopyMenu;

  /// Button: log everything eaten the day before again.
  ///
  /// In en, this message translates to:
  /// **'Same as the day before'**
  String get mealCopyDay;

  /// Menu entry: log that meal of the day before again.
  ///
  /// In en, this message translates to:
  /// **'{meal} of the day before'**
  String mealCopySlot(String meal);

  /// A nutrient.
  ///
  /// In en, this message translates to:
  /// **'Fibre'**
  String get macroFiber;

  /// Protein of a food, a meal or a day.
  ///
  /// In en, this message translates to:
  /// **'{grams} g protein'**
  String macroProteinGrams(String grams);

  /// Under the week's bars when kcal are hidden.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day logged: {grams} g of protein.} other{Average of the {days} days logged: {grams} g of protein.}}'**
  String macroWeekProtein(int days, String grams);

  /// Switch: hide kcal.
  ///
  /// In en, this message translates to:
  /// **'Protein and fibre only'**
  String get macroQuiet;

  /// Under the switch.
  ///
  /// In en, this message translates to:
  /// **'No calories anywhere'**
  String get macroQuietBody;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'More carbs on training days'**
  String get macroCycle;

  /// Under the switch.
  ///
  /// In en, this message translates to:
  /// **'Fewer on the others: the week stays the same'**
  String get macroCycleBody;

  /// Under the day's macros, when carbs follow the workouts.
  ///
  /// In en, this message translates to:
  /// **'Training day. Without a workout it would be {kcal} kcal.'**
  String macroCycleTraining(String kcal);

  /// Under the day's macros, when carbs follow the workouts.
  ///
  /// In en, this message translates to:
  /// **'A day without a workout. With one it would be {kcal} kcal.'**
  String macroCycleRest(String kcal);

  /// Under a number of grams.
  ///
  /// In en, this message translates to:
  /// **'fibre a day'**
  String get bodyEatFiber;

  /// Under the daily targets.
  ///
  /// In en, this message translates to:
  /// **'Estimates from the Mifflin-St Jeor formula and {grams} g of protein per kg of fat-free mass. With a medical condition, a pregnancy or a difficult relationship with food, leave the numbers alone and talk to a doctor or a dietitian.'**
  String bodyEatNoteLean(String grams);

  /// Title of the card with the energy estimate.
  ///
  /// In en, this message translates to:
  /// **'What you use, by your logs'**
  String get energyTitle;

  /// Under a number of kcal.
  ///
  /// In en, this message translates to:
  /// **'a day to keep your weight'**
  String get energyADay;

  /// In the energy card while there is too little logged.
  ///
  /// In en, this message translates to:
  /// **'The figure above comes from a formula. With four weeks of food and weigh-ins, PlateLog works out your own.'**
  String get energyCalibrating;

  /// Under "6 of 10".
  ///
  /// In en, this message translates to:
  /// **'days of food'**
  String get energyFoodDays;

  /// Under "2 of 4".
  ///
  /// In en, this message translates to:
  /// **'weigh-ins, two weeks apart or more'**
  String get energyWeighIns;

  /// How the energy estimate was worked out. change is signed, e.g. "−0.4 kg".
  ///
  /// In en, this message translates to:
  /// **'{days, plural, other{Over the last four weeks you logged {days} full days, {kcal} kcal on average, while your weight moved by {change} a week.}}'**
  String energyWhy(int days, String kcal, String change);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Make {kcal} kcal my target'**
  String energyUse(String kcal);

  /// Snackbar after taking over the target.
  ///
  /// In en, this message translates to:
  /// **'Your target is {kcal} kcal'**
  String energyUsed(String kcal);

  /// Under the energy estimate.
  ///
  /// In en, this message translates to:
  /// **'It is worked out every Monday, and nothing changes until you say so. Food you leave out is left out here too, so the target still fits the way you log.'**
  String get energyNote;

  /// Switch: work out the energy used from food and weight.
  ///
  /// In en, this message translates to:
  /// **'Learn from my logs'**
  String get energySwitch;

  /// Under the switch.
  ///
  /// In en, this message translates to:
  /// **'What you use, from your food and your weight'**
  String get energySwitchBody;

  /// After the note on the figure in twelve weeks: the weight if the last weeks go on.
  ///
  /// In en, this message translates to:
  /// **'At your present pace: {weight}.'**
  String bodyForecastPace(String weight);

  /// Under the check-in's title when some answers were filled in from the Body screen.
  ///
  /// In en, this message translates to:
  /// **'What you logged today is filled in: change it if it’s off.'**
  String get readinessFromHabits;

  /// A day without a value.
  ///
  /// In en, this message translates to:
  /// **'not logged'**
  String get habitNotLogged;

  /// Under the squares of the last five weeks.
  ///
  /// In en, this message translates to:
  /// **'The brighter a day is, the closer it came to your target.'**
  String get bodyFiveWeeksHabits;

  /// Title of a card.
  ///
  /// In en, this message translates to:
  /// **'Habits and recovery'**
  String get habitTrends;

  /// Under the title of the habits' lines.
  ///
  /// In en, this message translates to:
  /// **'The last seven days, and each week before them. Dashed: your target.'**
  String get habitTrendsHint;

  /// How often a habit was done in the last week.
  ///
  /// In en, this message translates to:
  /// **'{days} of 7 days'**
  String habitDaysOf7(int days);

  /// How far back a chart goes.
  ///
  /// In en, this message translates to:
  /// **'5 weeks'**
  String get bodyRange5Weeks;

  /// How far back a chart goes.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get bodyRange6Months;

  /// Under the habits' lines.
  ///
  /// In en, this message translates to:
  /// **'{nights, plural, other{Under 7 hours in {short} of the last {nights} nights logged.}}'**
  String sleepShortNights(int short, int nights);

  /// A gentle note after two or more nights under 6.5 hours.
  ///
  /// In en, this message translates to:
  /// **'{nights} short nights in a row: big lifts like the squat feel it first. An early night does more than another set.'**
  String sleepWearing(int nights);

  /// Title of a card.
  ///
  /// In en, this message translates to:
  /// **'Patterns in your logs'**
  String get patternsTitle;

  /// Under the title: what the percentages are.
  ///
  /// In en, this message translates to:
  /// **'How much stronger or weaker each lift was than its time before, on average.'**
  String get patternsIntro;

  /// Two groups of workouts compared.
  ///
  /// In en, this message translates to:
  /// **'After a full night or a short one'**
  String get patternSleep;

  /// A group of workouts.
  ///
  /// In en, this message translates to:
  /// **'7 h or more'**
  String get patternSleepGood;

  /// A group of workouts.
  ///
  /// In en, this message translates to:
  /// **'under 6.5 h'**
  String get patternSleepPoor;

  /// Two groups of workouts compared.
  ///
  /// In en, this message translates to:
  /// **'After a day with enough protein or too little'**
  String get patternProtein;

  /// A group of workouts.
  ///
  /// In en, this message translates to:
  /// **'90% or more of the target'**
  String get patternProteinGood;

  /// A group of workouts.
  ///
  /// In en, this message translates to:
  /// **'under 75%'**
  String get patternProteinPoor;

  /// Two groups of workouts compared.
  ///
  /// In en, this message translates to:
  /// **'On a day you felt well or tired'**
  String get patternEnergy;

  /// A group of workouts: how the lifter felt.
  ///
  /// In en, this message translates to:
  /// **'good or better'**
  String get patternEnergyGood;

  /// A group of workouts: how the lifter felt.
  ///
  /// In en, this message translates to:
  /// **'tired or drained'**
  String get patternEnergyPoor;

  /// How many workouts are in a group, and their sets on average.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 workout} other{{count} workouts}}\n{sets} sets each'**
  String patternGroup(int count, String sets);

  /// The two groups differ by more than chance usually does.
  ///
  /// In en, this message translates to:
  /// **'A difference you can see in your logs so far.'**
  String get patternClear;

  /// The two groups differ by less than chance can.
  ///
  /// In en, this message translates to:
  /// **'Too close to tell apart so far.'**
  String get patternUnclear;

  /// Under the patterns.
  ///
  /// In en, this message translates to:
  /// **'This describes the last six months of your logs. It can’t say what caused what.'**
  String get patternsNote;

  /// A muscle's week: sets of exercises for it, and sets where it only helped.
  ///
  /// In en, this message translates to:
  /// **'{indirect, plural, =0{{direct, plural, =1{1 set for it in the last 7 days.} other{{direct} sets for it in the last 7 days.}}} other{{direct, plural, =1{1 set} other{{direct} sets}} for it in the last 7 days, and {indirect} where it helped, which count half.}}'**
  String volumeSplit(int direct, int indirect);

  /// A muscle's weekly sets, under 5.
  ///
  /// In en, this message translates to:
  /// **'That is little: about {sets} a week is a solid base.'**
  String volumeLittle(int sets);

  /// A muscle's weekly sets, 5 to 9.
  ///
  /// In en, this message translates to:
  /// **'It helps already; about {sets} a week is a solid base.'**
  String volumeSome(int sets);

  /// A muscle's weekly sets, over 20.
  ///
  /// In en, this message translates to:
  /// **'Over {sets} there is little more to gain: resting well does more.'**
  String volumePlenty(int sets);

  /// Choice: how sets are counted for a muscle that only helped.
  ///
  /// In en, this message translates to:
  /// **'Help counts half'**
  String get volumeHalf;

  /// Choice: how sets are counted for a muscle that only helped.
  ///
  /// In en, this message translates to:
  /// **'Every set whole'**
  String get volumeWhole;

  /// Under the sets per muscle.
  ///
  /// In en, this message translates to:
  /// **'The first muscle an exercise lists gets the whole set, the others half. Tap one to learn about it.'**
  String get volumeHalfHint;

  /// Under the muscle groups field.
  ///
  /// In en, this message translates to:
  /// **'The main one first: on the Body screen the others count half.'**
  String get exerciseFormMusclesOrder;

  /// Name of the view of the figure that shows how recovered each muscle is, and title in a muscle's sheet.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get recoveryTitle;

  /// Over the figure in the recovery view.
  ///
  /// In en, this message translates to:
  /// **'Red: still recovering'**
  String get recoveryLegend;

  /// How recovered a muscle is.
  ///
  /// In en, this message translates to:
  /// **'Ready to train.'**
  String get recoveryDone;

  /// How recovered a muscle is.
  ///
  /// In en, this message translates to:
  /// **'Still recovering.'**
  String get recoveryUnderway;

  /// How recovered a muscle is.
  ///
  /// In en, this message translates to:
  /// **'Just worked: give it time.'**
  String get recoveryTired;

  /// After how recovered a muscle is.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =0{Last worked less than an hour ago.} =1{Last worked an hour ago.} other{Last worked {hours} hours ago.}}'**
  String recoverySince(int hours);

  /// Under how recovered a muscle is.
  ///
  /// In en, this message translates to:
  /// **'A rough estimate from your sets and the hours since. How it feels counts more.'**
  String get recoveryNote;

  /// Label of a photo's date.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get bodyPhotoBefore;

  /// Label of a photo's date.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get bodyPhotoAfter;

  /// Time between two photos.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}}'**
  String bodyPhotoDays(int days);

  /// Time between two photos.
  ///
  /// In en, this message translates to:
  /// **'{weeks, plural, =1{1 week} other{{weeks} weeks}}'**
  String bodyPhotoWeeks(int weeks);

  /// How much the waist changed between two photos, e.g. "waist −3.5 cm".
  ///
  /// In en, this message translates to:
  /// **'waist {change}'**
  String bodyPhotoWaist(String change);

  /// Button that shows the previous photo of the same view in the corner.
  ///
  /// In en, this message translates to:
  /// **'The photo before'**
  String get bodyPhotoPrevious;

  /// Export menu entry.
  ///
  /// In en, this message translates to:
  /// **'Habits (CSV)'**
  String get exportHabits;

  /// What the habits export holds, in a sentence.
  ///
  /// In en, this message translates to:
  /// **'one row for each habit and day'**
  String get exportHabitsBody;

  /// Export menu entry.
  ///
  /// In en, this message translates to:
  /// **'Food (CSV)'**
  String get exportFood;

  /// What the food export holds, in a sentence.
  ///
  /// In en, this message translates to:
  /// **'one row for each food you ate'**
  String get exportFoodBody;

  /// Checkbox before the PDF report is written.
  ///
  /// In en, this message translates to:
  /// **'Include body and habits'**
  String get pdfWithBody;

  /// Under the checkbox.
  ///
  /// In en, this message translates to:
  /// **'Weight, girths, and your average day of sleep, steps, water and food.'**
  String get pdfWithBodyHint;

  /// Heading in the PDF report.
  ///
  /// In en, this message translates to:
  /// **'Body and habits'**
  String get pdfBodyTitle;

  /// In the PDF report, under Body and habits.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged in this time.'**
  String get pdfBodyEmpty;

  /// In the PDF report: the smoothed weight at the start and at the end.
  ///
  /// In en, this message translates to:
  /// **'Weight, trend'**
  String get pdfWeightTrend;

  /// In the PDF report: kcal eaten.
  ///
  /// In en, this message translates to:
  /// **'Energy eaten'**
  String get pdfEnergy;

  /// In the PDF report: an average.
  ///
  /// In en, this message translates to:
  /// **'{amount} a day'**
  String pdfADay(String amount);

  /// Name of one of the drawings to choose for a habit, for a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Drawing {number}'**
  String habitIcon(int number);

  /// Menu item on the set logged last in the running workout: takes it back at once, with the rest it started.
  ///
  /// In en, this message translates to:
  /// **'Undo set'**
  String get setsUndoSet;

  /// Instead of energyWhy when the estimate is from weeks ago. date is e.g. "Dec 14"; days is 10 or more.
  ///
  /// In en, this message translates to:
  /// **'In the four weeks up to {date} you logged {days} full days, {kcal} kcal on average, while your weight moved by {change} a week. Since then too little is logged to work it out again.'**
  String energyWhyUntil(String date, int days, String kcal, String change);

  /// In the energy card, under the counts of what is logged, once an estimate is certain.
  ///
  /// In en, this message translates to:
  /// **'That is enough: your own figure comes next Monday.'**
  String get energyOnMonday;

  /// In the energy card: enough weigh-ins, but too close together.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 more day needed between the first and the last weigh-in.} other{{days} more days needed between the first and the last weigh-in.}}'**
  String energySpan(int days);

  /// Button that confirms undoing a restore, a merge or a reset. Next to Cancel, so the two must read differently (in Italian both would be Annulla)
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get backupsUndoConfirmButton;

  /// Dialog shown once, as the first rest starts without Android's exact alarm permission
  ///
  /// In en, this message translates to:
  /// **'Rest alert on time?'**
  String get exactAlarmAskTitle;

  /// Body of exactAlarmAskTitle. Alarms & reminders is the name of Android's own page
  ///
  /// In en, this message translates to:
  /// **'When PlateLog isn\'t on screen, Android can tell you a rest is over a few minutes late. To get the alert on time, allow “Alarms & reminders” on the next page.'**
  String get exactAlarmAskBody;

  /// Button of exactAlarmAskTitle: goes to Android's page. Next to coachNotNow
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get exactAlarmAskOpen;

  /// Badge on the first selected muscle chip in the exercise form.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get exerciseFormMuscleMain;

  /// Screen reader label for the main selected muscle chip.
  ///
  /// In en, this message translates to:
  /// **'{muscle}, main muscle'**
  String exerciseFormMuscleMainSemantics(String muscle);

  /// Tooltip on a secondary selected muscle chip that promotes it to main on tap.
  ///
  /// In en, this message translates to:
  /// **'Make {muscle} the main muscle'**
  String exerciseFormMuscleMakeMain(String muscle);

  /// Delete button tooltip on a selected muscle chip.
  ///
  /// In en, this message translates to:
  /// **'Remove {muscle}'**
  String exerciseFormMuscleRemove(String muscle);

  /// Hint under the selected muscle chips when more than one is chosen.
  ///
  /// In en, this message translates to:
  /// **'Tap another selected muscle to make it main.'**
  String get exerciseFormMuscleTapToMakeMain;

  /// Chip that opens a dialog to add a custom muscle name.
  ///
  /// In en, this message translates to:
  /// **'Other…'**
  String get exerciseFormMuscleOther;

  /// Title of the dialog to enter a custom muscle group.
  ///
  /// In en, this message translates to:
  /// **'Other muscle'**
  String get exerciseFormMuscleOtherTitle;

  /// Hint inside the custom muscle input dialog.
  ///
  /// In en, this message translates to:
  /// **'e.g., Hip flexors'**
  String get exerciseFormMuscleOtherHint;

  /// Screen reader label for the small 3D figure in the exercise form.
  ///
  /// In en, this message translates to:
  /// **'Preview of the muscles worked. Drag to turn, tap a muscle to toggle it.'**
  String get exerciseFormFigureLabel;

  /// Title of the Key Lifts card at the top of the Analytics tab.
  ///
  /// In en, this message translates to:
  /// **'Key lifts'**
  String get analyticsKeyLifts;

  /// Subtitle of Key Lifts card when using the coach's main lifts automatically.
  ///
  /// In en, this message translates to:
  /// **'Your main lifts · 21-day windows'**
  String get analyticsKeyLiftsSubtitleAuto;

  /// Subtitle of Key Lifts card when showing the lifter's pinned lifts.
  ///
  /// In en, this message translates to:
  /// **'Pinned lifts · 21-day windows'**
  String get analyticsKeyLiftsSubtitlePinned;

  /// Empty state of the Key Lifts card when there are no lifts to show.
  ///
  /// In en, this message translates to:
  /// **'Log a few workouts and your main lifts will appear here.'**
  String get analyticsKeyLiftsEmpty;

  /// Period selector chip on the Key Lifts card (3, 6 or 12 months).
  ///
  /// In en, this message translates to:
  /// **'{months} months'**
  String analyticsKeyLiftsPeriodMonths(int months);

  /// Caption below the Key Lifts period selector showing when a locked period unlocks.
  ///
  /// In en, this message translates to:
  /// **'{months} months opens {date}'**
  String analyticsKeyLiftsOpensOn(int months, String date);

  /// Message on the Key Lifts card when even the 3-month comparison has not unlocked yet.
  ///
  /// In en, this message translates to:
  /// **'3-month comparison opens {date}.'**
  String analyticsKeyLiftsNoPeriodYet(String date);

  /// Key lift status when the earlier 21-day window has fewer than 2 qualifying sessions.
  ///
  /// In en, this message translates to:
  /// **'Not enough then'**
  String get analyticsKeyLiftsNotEnoughThen;

  /// Key lift status when the current 21-day window has fewer than 2 qualifying sessions.
  ///
  /// In en, this message translates to:
  /// **'Not enough now'**
  String get analyticsKeyLiftsNotEnoughNow;

  /// Key lift status when neither 21-day window has at least 2 qualifying sessions.
  ///
  /// In en, this message translates to:
  /// **'Not enough data'**
  String get analyticsKeyLiftsNotEnoughBoth;

  /// Key lift status when one window has weights and the other none, so there is no change to show.
  ///
  /// In en, this message translates to:
  /// **'Logging changed'**
  String get analyticsKeyLiftsLoggingChanged;

  /// Under a key lift whose numbers jump as if its load type or 'both sides' had changed. It may also be real progress.
  ///
  /// In en, this message translates to:
  /// **'A big jump: they only compare if you log it as you did before.'**
  String get analyticsKeyLiftsJumped;

  /// Primary value line for an external key lift showing estimated 1RM then-to-now.
  ///
  /// In en, this message translates to:
  /// **'e1RM {value}'**
  String analyticsKeyLiftsE1rmLabel(String value);

  /// Secondary line for an external key lift showing best weight/set then-to-now.
  ///
  /// In en, this message translates to:
  /// **'Best {value}'**
  String analyticsKeyLiftsBestLabel(String value);

  /// Secondary line for a weighted bodyweight key lift when most reps exceeded the top weighted set's reps.
  ///
  /// In en, this message translates to:
  /// **'Most reps {value}'**
  String analyticsKeyLiftsMostRepsLabel(String value);

  /// Pair of then and now values for one key lift. The space after the arrow doesn't break.
  ///
  /// In en, this message translates to:
  /// **'{thenValue} → {nowValue}'**
  String analyticsKeyLiftsThenToNow(String thenValue, String nowValue);

  /// Formatted load and reps for one key lift window best.
  ///
  /// In en, this message translates to:
  /// **'{load} × {reps}'**
  String analyticsKeyLiftsSetValue(String load, String reps);

  /// Per-side rep count for a both-sides key lift.
  ///
  /// In en, this message translates to:
  /// **'{reps}/side'**
  String analyticsKeyLiftsRepsPerSide(int reps);

  /// Rep count for a reps-only key lift.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rep} other{{count} reps}}'**
  String analyticsKeyLiftsRepsOnlyValue(int count);

  /// Positive rep delta for a key lift.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 rep} other{+{count} reps}}'**
  String analyticsKeyLiftsRepsUp(int count);

  /// Negative rep delta for a key lift.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{−1 rep} other{−{count} reps}}'**
  String analyticsKeyLiftsRepsDown(int count);

  /// Positive per-side rep delta for a both-sides key lift.
  ///
  /// In en, this message translates to:
  /// **'+{count}/side'**
  String analyticsKeyLiftsRepsPerSideUp(int count);

  /// Negative per-side rep delta for a both-sides key lift.
  ///
  /// In en, this message translates to:
  /// **'−{count}/side'**
  String analyticsKeyLiftsRepsPerSideDown(int count);

  /// Positive weight delta for a key lift.
  ///
  /// In en, this message translates to:
  /// **'+{weight}'**
  String analyticsKeyLiftsWeightDeltaUp(String weight);

  /// Negative weight delta for a key lift.
  ///
  /// In en, this message translates to:
  /// **'−{weight}'**
  String analyticsKeyLiftsWeightDeltaDown(String weight);

  /// Positive e1RM delta with percentage for an external key lift.
  ///
  /// In en, this message translates to:
  /// **'+{weight} (+{percent}%)'**
  String analyticsKeyLiftsE1rmDeltaUp(String weight, String percent);

  /// Negative e1RM delta with percentage for an external key lift.
  ///
  /// In en, this message translates to:
  /// **'−{weight} (−{percent}%)'**
  String analyticsKeyLiftsE1rmDeltaDown(String weight, String percent);

  /// Improvement delta on an assisted key lift (less counterweight/band assistance).
  ///
  /// In en, this message translates to:
  /// **'{weight} less assist'**
  String analyticsKeyLiftsLessAssist(String weight);

  /// Regression delta on an assisted key lift (more counterweight/band assistance).
  ///
  /// In en, this message translates to:
  /// **'{weight} more assist'**
  String analyticsKeyLiftsMoreAssist(String weight);

  /// Delta label when a key lift has the same performance then and now.
  ///
  /// In en, this message translates to:
  /// **'No change'**
  String get analyticsKeyLiftsSteady;

  /// Tooltip and sheet title for pinning up to 6 key lifts.
  ///
  /// In en, this message translates to:
  /// **'Choose key lifts'**
  String get analyticsKeyLiftsChoose;

  /// Subtitle inside the Key Lifts picker sheet.
  ///
  /// In en, this message translates to:
  /// **'Pin up to {max} lifts, or leave empty to use your coach\'s main lifts.'**
  String analyticsKeyLiftsChooseSubtitle(int max);

  /// Badge showing how many key lifts are currently pinned out of the maximum.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max}'**
  String analyticsKeyLiftsSelectedCount(int count, int max);

  /// Button inside the Key Lifts picker sheet to clear pins and revert to the coach's main lifts.
  ///
  /// In en, this message translates to:
  /// **'Use auto'**
  String get analyticsKeyLiftsUseAuto;

  /// Exercise overflow menu item in an active workout to replace this exercise with another.
  ///
  /// In en, this message translates to:
  /// **'Swap for…'**
  String get setsSwapFor;

  /// Subtitle on the disabled Swap menu item once the exercise already has logged sets.
  ///
  /// In en, this message translates to:
  /// **'Only before logging sets'**
  String get setsSwapHasSets;

  /// Title of the exercise picker sheet when swapping an exercise in an active workout.
  ///
  /// In en, this message translates to:
  /// **'Swap {exercise}'**
  String workoutSwapTitle(String exercise);

  /// SnackBar message shown after swapping an exercise in an active workout.
  ///
  /// In en, this message translates to:
  /// **'Swapped {from} for {to}'**
  String workoutSwapped(String from, String to);

  /// Caption above the exercise list in the swap picker when candidates are ranked by muscle similarity.
  ///
  /// In en, this message translates to:
  /// **'Similar muscles first'**
  String get pickerSimilarFirst;

  /// Workout menu item and bottom-sheet title for reordering exercises in the active workout.
  ///
  /// In en, this message translates to:
  /// **'Reorder exercises'**
  String get workoutReorderExercises;

  /// Explanation in the workout reorder sheet of how exercise order affects coach targets.
  ///
  /// In en, this message translates to:
  /// **'In a workout, the coach follows the order sets are logged, so moving a lift changes nothing until then. A template’s order decides the targets on the next-workout card.'**
  String get workoutReorderCoachNote;

  /// Short note above the reorderable exercise list in the template editor.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. The template’s order sets the targets on the next-workout card.'**
  String get templateReorderHint;

  /// Title of the screen that edits a saved meal.
  ///
  /// In en, this message translates to:
  /// **'Edit meal'**
  String get mealEditTitle;

  /// Snackbar after saving changes to a saved meal.
  ///
  /// In en, this message translates to:
  /// **'{meal}: saved'**
  String mealUpdated(String meal);

  /// Shown when every food has been removed while editing a saved meal.
  ///
  /// In en, this message translates to:
  /// **'A meal needs at least one food. Add one to save, or delete the meal from its sheet.'**
  String get mealEditEmpty;

  /// Note at the bottom of the edit meal screen.
  ///
  /// In en, this message translates to:
  /// **'Changes apply the next time you log this meal. Days already logged stay as they are.'**
  String get mealEditHistoryNote;

  /// Tooltip for removing a food from a saved meal.
  ///
  /// In en, this message translates to:
  /// **'Remove {food}'**
  String mealRemoveItem(String food);

  /// Accessibility action to move a food one place higher in a saved meal.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get mealMoveUp;

  /// Accessibility action to move a food one place lower in a saved meal.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get mealMoveDown;

  /// Heading of the curve of weekly energy estimates in the energy card.
  ///
  /// In en, this message translates to:
  /// **'Over time'**
  String get energyOverTime;

  /// Legend of the curve of energy used a day, by the logs. Short.
  ///
  /// In en, this message translates to:
  /// **'You use'**
  String get energyLineUsed;

  /// Legend of the curve of energy eaten a day. Short.
  ///
  /// In en, this message translates to:
  /// **'You eat'**
  String get energyLineEaten;

  /// Note under the curve of weekly energy estimates.
  ///
  /// In en, this message translates to:
  /// **'A point is a Monday, worked out from the four weeks before it. A gap is a time with too little logged. The oldest points lean more on the formula.'**
  String get energyOverTimeNote;

  /// Change of the weight and of the waist between two measurements at least six weeks apart. weight and waist are a signed change, or changeSteady.
  ///
  /// In en, this message translates to:
  /// **'In {weeks} weeks: weight {weight}, waist {waist}'**
  String weightWaist(int weeks, String weight, String waist);

  /// A change too small to count, with its figure: "steady (−0.2 kg)".
  ///
  /// In en, this message translates to:
  /// **'steady ({change})'**
  String changeSteady(String change);

  /// Said when the weight is steady and the waist is smaller. It describes, it doesn’t promise.
  ///
  /// In en, this message translates to:
  /// **'A steady weight with a smaller waist usually means less fat and more muscle.'**
  String get weightWaistRecomp;

  /// Said when the weight is up and the waist is steady.
  ///
  /// In en, this message translates to:
  /// **'Gaining weight with a steady waist usually means that little of it is fat.'**
  String get weightWaistGain;

  /// Said when the weight and the waist are both down.
  ///
  /// In en, this message translates to:
  /// **'Weight and waist going down together usually means that most of it is fat.'**
  String get weightWaistLoss;

  /// How many of the day’s meals have enough protein, in the macro tracker.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 meal} other{{count} meals}} with {grams} g of protein or more'**
  String proteinMeals(int count, int grams);

  /// Note under proteinMeals when most of the day’s protein has no meal.
  ///
  /// In en, this message translates to:
  /// **'Food logged without a meal isn’t counted here.'**
  String get proteinMealsPartial;

  /// Heading of the habits on training days against rest days.
  ///
  /// In en, this message translates to:
  /// **'Training days and rest days'**
  String get habitTrainingTitle;

  /// A habit’s average on days with a workout and on days without, with their units.
  ///
  /// In en, this message translates to:
  /// **'{habit}: {training} on training days, {rest} on rest days'**
  String habitTrainingSplit(String habit, String training, String rest);

  /// Note under the habits on training and rest days.
  ///
  /// In en, this message translates to:
  /// **'Averages of the days you logged in the last 12 weeks. It doesn’t say what causes what.'**
  String get habitTrainingNote;

  /// Title of the card with pairs of opposing muscles.
  ///
  /// In en, this message translates to:
  /// **'Opposite muscles, last 30 days'**
  String get balanceTitle;

  /// The back as a whole, beside the chest in a pair.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get balanceBack;

  /// The front and side shoulders together, beside the rear ones in a pair.
  ///
  /// In en, this message translates to:
  /// **'Front and side shoulders'**
  String get balanceShoulders;

  /// Screen reader: a pair of muscles and the sets of each.
  ///
  /// In en, this message translates to:
  /// **'{first} {firstSets}, {second} {secondSets}'**
  String balanceSemantics(
    String first,
    String firstSets,
    String second,
    String secondSets,
  );

  /// Quiet note under a pair when one side has much fewer sets.
  ///
  /// In en, this message translates to:
  /// **'{muscle}: less than half the sets of the other'**
  String balanceLess(String muscle);

  /// Screen reader hint: what a tap on a pair does.
  ///
  /// In en, this message translates to:
  /// **'Show on the figure'**
  String get balanceShow;

  /// Note under the pairs of opposing muscles.
  ///
  /// In en, this message translates to:
  /// **'A muscle an exercise only helps with gets half a set. There is no proven right ratio. Tap a pair to see the one with fewer sets.'**
  String get balanceNote;

  /// Tooltip of the button that changes how the previous photo is shown, first of three states.
  ///
  /// In en, this message translates to:
  /// **'The photo before: in the corner'**
  String get bodyPhotoGhostCorner;

  /// Tooltip, second of three states: see-through over the photo.
  ///
  /// In en, this message translates to:
  /// **'The photo before: over this one'**
  String get bodyPhotoGhostOver;

  /// Tooltip, third of three states.
  ///
  /// In en, this message translates to:
  /// **'The photo before: hidden'**
  String get bodyPhotoGhostOff;

  /// Title of the page with every personal record and round total, by month.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get recordsTitle;

  /// Button that opens the page with every record.
  ///
  /// In en, this message translates to:
  /// **'All records'**
  String get recordsAll;

  /// The records page with nothing on it.
  ///
  /// In en, this message translates to:
  /// **'Your personal records and round totals will be listed here, month by month.'**
  String get recordsEmpty;

  /// Note at the end of the records page.
  ///
  /// In en, this message translates to:
  /// **'A total belongs to the workout that crossed it. If you add or delete a past workout, it is worked out again.'**
  String get recordsNote;

  /// The records page when reading failed.
  ///
  /// In en, this message translates to:
  /// **'Could not load your records'**
  String get recordsLoadError;

  /// A round total of working sets; the count is formatted already.
  ///
  /// In en, this message translates to:
  /// **'{count} working sets'**
  String milestoneSets(String count);

  /// A round total of weight times reps, with its unit.
  ///
  /// In en, this message translates to:
  /// **'{weight} moved'**
  String milestoneVolume(String weight);

  /// Caption: this card covers the whole history.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get analyticsAllTime;

  /// First sentence under the muscle volume chart: what it covers.
  ///
  /// In en, this message translates to:
  /// **'By week, the latest 12 at most in the selected range.'**
  String get analyticsWeeksCovered;

  /// In a list of what a backup holds much less of. Lower case.
  ///
  /// In en, this message translates to:
  /// **'workouts'**
  String get contentWorkouts;

  /// In a list of what a backup holds much less of. Lower case.
  ///
  /// In en, this message translates to:
  /// **'food entries'**
  String get contentFood;

  /// In a list of what a backup holds much less of. Lower case.
  ///
  /// In en, this message translates to:
  /// **'days with habits'**
  String get contentHabitDays;

  /// In a list of what a backup holds much less of. Lower case.
  ///
  /// In en, this message translates to:
  /// **'weigh-ins'**
  String get contentWeighIns;

  /// In a list of what a backup holds much less of. Lower case.
  ///
  /// In en, this message translates to:
  /// **'measurements'**
  String get contentMeasurements;

  /// Button that removes the leftovers the data check found.
  ///
  /// In en, this message translates to:
  /// **'Clean up'**
  String get healthCleanButton;

  /// Title of the dialog before the clean-up.
  ///
  /// In en, this message translates to:
  /// **'Clean up the leftovers?'**
  String get healthCleanTitle;

  /// Before the list of leftovers that are removed.
  ///
  /// In en, this message translates to:
  /// **'What goes:'**
  String get healthCleanGoes;

  /// In the list of what the clean-up removes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{the missing exercise of 1 template} other{the missing exercises of {count} templates}}'**
  String healthCleanTemplates(int count);

  /// In the clean-up dialog: sets are kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 set without its exercise gets an archived one, so you can see it again.} other{{count} sets without their exercise get an archived one, so you can see them again.}}'**
  String healthCleanSets(int count);

  /// Last lines of the clean-up dialog.
  ///
  /// In en, this message translates to:
  /// **'No workout, set or weigh-in is deleted. You can undo this for 7 days in Settings → Backups.'**
  String get healthCleanSafe;

  /// Snackbar after the clean-up.
  ///
  /// In en, this message translates to:
  /// **'Cleaned up. Undo is in Settings → Backups.'**
  String get healthCleanDone;

  /// Snackbar when the clean-up failed.
  ///
  /// In en, this message translates to:
  /// **'The clean-up failed, and nothing was changed: {error}'**
  String healthCleanFailed(String error);

  /// Where to go for sets dated in the future.
  ///
  /// In en, this message translates to:
  /// **'Workouts of {dates}. Open them in Progress → History and correct the date.'**
  String healthWhereFuture(String dates);

  /// Where to go for doubled set numbers.
  ///
  /// In en, this message translates to:
  /// **'Workouts of {dates}. Nothing is lost; if a set is there twice, delete one in Progress → History.'**
  String healthWhereDuplicate(String dates);

  /// Where to go with several workouts in progress.
  ///
  /// In en, this message translates to:
  /// **'Finish or cancel the one that is open, then start the app again for the next.'**
  String get healthWhereActive;

  /// About sets whose workout is gone.
  ///
  /// In en, this message translates to:
  /// **'They stay as they are. A backup from before may still have their workout.'**
  String get healthWhereNoWorkout;

  /// What to do about a damaged database file.
  ///
  /// In en, this message translates to:
  /// **'Restore a copy from Settings → Backups.'**
  String get healthWhereIntegrity;

  /// Title of the Undo card after a clean-up.
  ///
  /// In en, this message translates to:
  /// **'Undo the clean-up'**
  String get backupsUndoRepair;

  /// Under a dated copy whose file was deleted outside the app.
  ///
  /// In en, this message translates to:
  /// **'The file is gone, or the app can’t read it any more'**
  String get backupsGone;

  /// Button for a dated copy whose file is gone.
  ///
  /// In en, this message translates to:
  /// **'Remove from the list'**
  String get backupsForget;

  /// Export menu: the full backup, when backups are encrypted.
  ///
  /// In en, this message translates to:
  /// **'Everything (encrypted)'**
  String get exportSealed;

  /// What was exported.
  ///
  /// In en, this message translates to:
  /// **'every table, locked with your passphrase'**
  String get exportSealedBody;

  /// Export menu entry: the full backup and every spreadsheet in one file.
  ///
  /// In en, this message translates to:
  /// **'Everything (.zip)'**
  String get exportZip;

  /// What the zip export is, inside settingsExportedTo.
  ///
  /// In en, this message translates to:
  /// **'the full backup and every spreadsheet, in one file you can also restore from'**
  String get exportZipBody;

  /// Button after an export: opens Android’s share sheet with the file.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get exportShare;

  /// Snackbar when Android could not open the share sheet.
  ///
  /// In en, this message translates to:
  /// **'Could not share the file. It is still in Downloads.'**
  String get exportShareFailed;

  /// Heading of the choice of period before the PDF.
  ///
  /// In en, this message translates to:
  /// **'Which workouts'**
  String get pdfPeriodTitle;

  /// A period for the PDF.
  ///
  /// In en, this message translates to:
  /// **'Last {days} days'**
  String pdfPeriodDays(int days);

  /// A period for the PDF: the last 365 days.
  ///
  /// In en, this message translates to:
  /// **'Last year'**
  String get pdfPeriodYear;

  /// A period for the PDF: the whole history.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get pdfPeriodAll;

  /// Under a period for the PDF: how many workouts it has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no workouts} =1{1 workout} other{{count} workouts}}'**
  String pdfPeriodCount(int count);

  /// Under the title of the report: the days it covers.
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}'**
  String pdfCovers(String from, String to);

  /// The report of a period without a workout.
  ///
  /// In en, this message translates to:
  /// **'No completed workouts in this period.'**
  String get pdfNoneInPeriod;

  /// How often a habit was done in the report.
  ///
  /// In en, this message translates to:
  /// **'{done} of {days, plural, =1{1 day} other{{days} days}}'**
  String pdfHabitDays(int done, int days);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
