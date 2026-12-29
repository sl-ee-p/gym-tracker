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

  /// Trend change, positive.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% in 4 weeks'**
  String coachChangeUp(String percent);

  /// Trend change, negative.
  ///
  /// In en, this message translates to:
  /// **'−{percent}% in 4 weeks'**
  String coachChangeDown(String percent);

  /// Trend change under 1%.
  ///
  /// In en, this message translates to:
  /// **'Flat over 4 weeks'**
  String get coachChangeFlat;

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
  /// **'{count} of {target} sessions logged. Trends and stall checks start after {target}.'**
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

  /// Banner during a deload.
  ///
  /// In en, this message translates to:
  /// **'Deload session {done} of {total}'**
  String coachDeloadInProgress(int done, int total);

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

  /// Shown if the history can't be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the coach. Try again later.'**
  String get coachLoadError;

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

  /// Name given to a new empty workout (stored).
  ///
  /// In en, this message translates to:
  /// **'My Workout'**
  String get workoutDefaultName;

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
  /// **'This backup has far fewer workouts than the last one, so every older backup was kept. See Settings → Backups.'**
  String get workoutBackupShrank;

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

  /// Clears a form or value.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// Snackbar mid-superset.
  ///
  /// In en, this message translates to:
  /// **'Set added — on to the next exercise'**
  String get setAddedNext;

  /// Snackbar action.
  ///
  /// In en, this message translates to:
  /// **'Quick Rest (20s)'**
  String get setQuickRest;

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

  /// Starts the rest timer.
  ///
  /// In en, this message translates to:
  /// **'Start Timer'**
  String get restStart;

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
  /// **'Rest timer chime and reminders. Vibration stays on.'**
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
  /// **'Replace all data with an \"Everything (JSON)\" export'**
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

  /// Field.
  ///
  /// In en, this message translates to:
  /// **'Muscle Groups (comma separated)'**
  String get exerciseFormMuscles;

  /// Field hint. Muscle groups are stored in English, so the example stays English.
  ///
  /// In en, this message translates to:
  /// **'e.g., chest, triceps, shoulders'**
  String get exerciseFormMusclesHint;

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

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not start template: {error}'**
  String templatesStartError(String error);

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

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No more exercises available'**
  String get pickerNoMore;

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'All exercises are already in your workout'**
  String get pickerAllInWorkout;

  /// Exercise type chip: time-based.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get exerciseTypeTime;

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

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Exercise created. Tap it below to add it.'**
  String get pickerCreated;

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

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not repeat workout: {error}'**
  String detailRepeatError(String error);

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

  /// Screen title.
  ///
  /// In en, this message translates to:
  /// **'Workout History'**
  String get historyTitle;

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
  /// **'By calendar month'**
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

  /// Card title.
  ///
  /// In en, this message translates to:
  /// **'Training trend'**
  String get analyticsTrend;

  /// Card subtitle.
  ///
  /// In en, this message translates to:
  /// **'By week'**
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

  /// Records card subtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} logged'**
  String analyticsRecordsCount(int count);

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
  /// **'Your weekly workout and weigh-in reminders.'**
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

  /// Volume card for a bodyweight lift with no body weight logged.
  ///
  /// In en, this message translates to:
  /// **'Log your body weight to count volume'**
  String get progressVolumeNeedsBodyWeight;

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
  /// **'{table, select, user_profiles{profile and settings} exercise_categories{categories} exercises{exercises} workout_sessions{workouts} exercise_sets{sets} weight_entries{body weight} workout_templates{templates} workout_exercise_groups{supersets} body_measurements{measurements} coach_feedback{coach ratings} readiness{check-ins} other{other data}}'**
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

  /// Relative 1RM strength ratio to body weight shown on the coach card and insights sheet.
  ///
  /// In en, this message translates to:
  /// **'{ratio}× BW'**
  String coachRelativeStrength(String ratio);

  /// Fact line in the Why sheet when session scoring used RPE-adjusted e1RM.
  ///
  /// In en, this message translates to:
  /// **'1RM and trend account for your logged RPE (reps in reserve).'**
  String get coachWhyRpeAdjusted;

  /// Compact inline plate breakdown per side on the coach suggestion row.
  ///
  /// In en, this message translates to:
  /// **'{plates} / side'**
  String coachPlatesPerSide(String plates);

  /// Compact inline plate breakdown when the target is just the bar.
  ///
  /// In en, this message translates to:
  /// **'Empty bar'**
  String get coachPlatesEmptyBar;

  /// Chip on the coach suggestion row that opens the warm-up ramp for the suggested weight.
  ///
  /// In en, this message translates to:
  /// **'Warm up'**
  String get coachWarmupChip;

  /// Training block phase label for week 1.
  ///
  /// In en, this message translates to:
  /// **'Phase: Accumulation'**
  String get coachBlockPhaseAccumulation;

  /// Training block phase label for middle building weeks.
  ///
  /// In en, this message translates to:
  /// **'Phase: Intensification'**
  String get coachBlockPhaseIntensification;

  /// Training block phase label for the final week before deload.
  ///
  /// In en, this message translates to:
  /// **'Phase: Peaking'**
  String get coachBlockPhasePeaking;

  /// Training block phase label during a Strength peaking week.
  ///
  /// In en, this message translates to:
  /// **'Phase: Peaking (heavier loads before deload)'**
  String get coachBlockPhasePeakingStrength;

  /// Training block phase label during a Size peaking week.
  ///
  /// In en, this message translates to:
  /// **'Phase: Peaking (+1 volume set before deload)'**
  String get coachBlockPhasePeakingSize;

  /// Title of the Coach insights bottom sheet and its AppBar button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Coach insights'**
  String get coachInsightsTitle;

  /// Section title in Coach insights for readiness calibration.
  ///
  /// In en, this message translates to:
  /// **'Readiness calibration'**
  String get coachInsightsReadinessTitle;

  /// Readiness summary when no low days have been recorded.
  ///
  /// In en, this message translates to:
  /// **'No low-readiness workouts logged yet. Low days will start one step lighter until the coach sees how you lift on them.'**
  String get coachInsightsReadinessDefault;

  /// Readiness summary when calibration shifts targets lighter on low days.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Based on 1 low day, low readiness starts one step lighter.} other{Based on {count} low days, low readiness starts one step lighter.}}'**
  String coachInsightsReadinessShifts(int count);

  /// Readiness summary when calibration leaves targets unchanged on low days.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Based on 1 low day, your low days go fine so targets stay unchanged.} other{Based on {count} low days, your low days usually go fine so targets stay unchanged.}}'**
  String coachInsightsReadinessStays(int count);

  /// Section title in Coach insights listing lifts with rating calibration.
  ///
  /// In en, this message translates to:
  /// **'Tuned lifts'**
  String get coachInsightsCalibrationTitle;

  /// Empty state when no recently trained lift has feedback ratings.
  ///
  /// In en, this message translates to:
  /// **'Rate suggestions during workouts to tune individual lifts.'**
  String get coachInsightsCalibrationEmpty;

  /// Chip label for a lift calibrated to progress faster.
  ///
  /// In en, this message translates to:
  /// **'Pushing'**
  String get coachInsightsCalibrationPush;

  /// Chip label for a lift with neutral calibration.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get coachInsightsCalibrationStandard;

  /// Chip label for a lift calibrated to progress cautiously.
  ///
  /// In en, this message translates to:
  /// **'Careful'**
  String get coachInsightsCalibrationCareful;

  /// Subtitle showing how many ratings calibrated a lift.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 rating} other{{count} ratings}}'**
  String coachInsightsRatingsCount(int count);

  /// Section title in Coach insights for main lifts strength velocity.
  ///
  /// In en, this message translates to:
  /// **'Main lifts · 4-week trend'**
  String get coachInsightsVelocityTitle;

  /// Empty state when no main lift has a 4-week trend yet.
  ///
  /// In en, this message translates to:
  /// **'Log at least 3 sessions per lift to see 4-week strength trends.'**
  String get coachInsightsVelocityEmpty;

  /// Reason when an easy RPE just shy of the top of the range earns an early weight bump.
  ///
  /// In en, this message translates to:
  /// **'Last time you did {weight} × {reps} at an easy RPE {rpe}, so add weight now.'**
  String coachReasonRpeEasyProgress(String weight, int reps, String rpe);

  /// Reason when earlier sets in today's workout pre-fatigued shared muscle groups.
  ///
  /// In en, this message translates to:
  /// **'Already logged {sets} sets for shared muscles today, so start one step lighter.'**
  String coachReasonPreFatigued(int sets);

  /// Fact line in the Why sheet when the lifter is in a weight-loss trend.
  ///
  /// In en, this message translates to:
  /// **'Body weight is trending down (−{rate}%/week), so stall checks are more patient.'**
  String coachWhyCuttingContext(String rate);

  /// Positive strength trend over a custom number of days.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% in {days} days'**
  String coachChangeUpDays(String percent, int days);

  /// Negative strength trend over a custom number of days.
  ///
  /// In en, this message translates to:
  /// **'−{percent}% in {days} days'**
  String coachChangeDownDays(String percent, int days);

  /// Flat strength trend over a custom number of days.
  ///
  /// In en, this message translates to:
  /// **'Flat over {days} days'**
  String coachChangeFlatDays(int days);

  /// Positive strength trend over a custom number of weeks.
  ///
  /// In en, this message translates to:
  /// **'+{percent}% in {weeks} weeks'**
  String coachChangeUpWeeks(String percent, int weeks);

  /// Negative strength trend over a custom number of weeks.
  ///
  /// In en, this message translates to:
  /// **'−{percent}% in {weeks} weeks'**
  String coachChangeDownWeeks(String percent, int weeks);

  /// Flat strength trend over a custom number of weeks.
  ///
  /// In en, this message translates to:
  /// **'Flat over {weeks} weeks'**
  String coachChangeFlatWeeks(int weeks);

  /// Section title in the Why sheet when an exercise is stalled.
  ///
  /// In en, this message translates to:
  /// **'Break this plateau'**
  String get coachPlateauTitle;

  /// Rep-range pivot suggestion for a stalled lift.
  ///
  /// In en, this message translates to:
  /// **'Try a {min}–{max} rep range for 3–4 weeks for a fresh stimulus.'**
  String coachPlateauPivot(int min, int max);

  /// Intro line above suggested swap exercises for a stalled lift.
  ///
  /// In en, this message translates to:
  /// **'Or rotate to a similar lift in your library:'**
  String get coachPlateauSwaps;

  /// Section title in Coach insights showing under/over-trained muscle groups.
  ///
  /// In en, this message translates to:
  /// **'Muscle balance · last 4 weeks'**
  String get coachInsightsBalanceTitle;

  /// Message when no muscle group is flagged under- or over-trained.
  ///
  /// In en, this message translates to:
  /// **'Your trained muscle groups look well balanced over the last 4 weeks.'**
  String get coachInsightsBalanceBalanced;

  /// Subtitle for an under-trained muscle group.
  ///
  /// In en, this message translates to:
  /// **'Low share · {sets} sets'**
  String coachInsightsBalanceUnder(int sets);

  /// Subtitle for an over-trained muscle group.
  ///
  /// In en, this message translates to:
  /// **'High share · {sets} sets'**
  String coachInsightsBalanceOver(int sets);

  /// Compact coach target pill on the Exercise Progress tab.
  ///
  /// In en, this message translates to:
  /// **'Coach next: {target}'**
  String coachProgressNextTarget(String target);

  /// Card title on Workout Detail summarizing next-session takeaways.
  ///
  /// In en, this message translates to:
  /// **'Coach debrief'**
  String get coachDebriefTitle;

  /// Subsection in Coach debrief for lifts that earned addWeight.
  ///
  /// In en, this message translates to:
  /// **'Ready to add weight next time'**
  String get coachDebriefReadyUp;

  /// Subsection in Coach debrief for lifts that are stalled.
  ///
  /// In en, this message translates to:
  /// **'Stalled · consider deloading'**
  String get coachDebriefStalled;

  /// Headline on TrainingBlockCard during the week after a training block finishes.
  ///
  /// In en, this message translates to:
  /// **'{weeks}-week block complete'**
  String coachBlockDoneTitle(int weeks);

  /// Summary stats line for a completed training block.
  ///
  /// In en, this message translates to:
  /// **'{workouts} workouts · {sets} working sets · {records} PRs'**
  String coachBlockDoneSummary(int workouts, int sets, int records);

  /// CTA button on the completed training block recap card.
  ///
  /// In en, this message translates to:
  /// **'Plan next block'**
  String get coachBlockPlanNext;

  /// Tooltip on the per-lift reset button in Coach insights.
  ///
  /// In en, this message translates to:
  /// **'Reset calibration'**
  String get coachInsightsResetTooltip;

  /// Error shown when exercise progress fails to load.
  ///
  /// In en, this message translates to:
  /// **'Could not load progress for this exercise.'**
  String get progressExerciseLoadError;

  /// Error shown when body weight history fails to load.
  ///
  /// In en, this message translates to:
  /// **'Could not load body weight history.'**
  String get progressWeightLoadError;

  /// Note shown in plate calculator when target weight is less than the bar.
  ///
  /// In en, this message translates to:
  /// **'Target is below the empty bar weight ({bar}).'**
  String plateBelowBar(String bar);

  /// Default tooltip for overflow menus.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get commonMoreOptions;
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
