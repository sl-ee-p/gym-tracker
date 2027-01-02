import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_locale.dart';
import 'l10n/app_localizations.dart';
import 'models/feature_settings.dart';
import 'providers/body_provider.dart';
import 'providers/coach_provider.dart';
import 'providers/user_provider.dart';
import 'providers/exercise_provider.dart';
import 'providers/workout_provider.dart';
import 'providers/progress_provider.dart';
import 'providers/rest_timer_controller.dart';
import 'screens/home_screen.dart';
import 'screens/safe_mode_screen.dart';
import 'services/app_links.dart';
import 'services/backup_service.dart';
import 'services/database_helper.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'services/rest_timer_store.dart';
import 'services/workout_repository.dart';
import 'theme/app_theme.dart';
import 'utils/app_date.dart';
import 'widgets/pixel_snapped_scrolling.dart';
import 'widgets/exact_alarm_prompt.dart';
import 'widgets/habits_widget_sync.dart';

void main() {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  // Inter ships in the app. Off so a missing weight fails loudly in debug
  // instead of working there (where INTERNET is granted) and not in release.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Inter'], license);
  });
  runApp(const MyApp());
}

/// The settings [MaterialApp] is built from.
typedef _Look = ({
  Locale? locale,
  ThemeMode themeMode,
  int? accentLight,
  int? accentDark,
  int? highlightLight,
  int? highlightDark,
});

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => ExerciseProvider()),
        ChangeNotifierProvider(create: (_) => WorkoutProvider()),
        ChangeNotifierProvider(create: (_) => ProgressProvider()),
        // Reports go stale when finished workouts, weigh-ins or the coach's
        // settings change; the provider works out which it was.
        ChangeNotifierProxyProvider3<UserProvider, WorkoutProvider,
            ExerciseProvider, CoachProvider>(
          create: (_) => CoachProvider(),
          update: (_, user, workouts, exercises, coach) => coach!
            ..update(
              unit: user.weightUnit,
              defaultBarWeightKg: user.defaultBarWeightKg,
              enabled: user.coachEnabled,
              goal: user.coachGoal,
              backfillWorkoutId:
                  workouts.isBackfill ? workouts.activeWorkout?.id : null,
              backfillStart: workouts.backfillStart,
              bodyWeightKg: user.currentWeight,
              historyVersion: workouts.historyVersion,
              weighInVersion: user.weighInVersion,
              activeWorkoutId: workouts.activeWorkout?.id,
              activeSets: workouts.currentSets,
              exercises: exercises.exercises,
            ),
        ),
        // The Body screen's data. Nothing is read until it or its Home card
        // is on screen.
        ChangeNotifierProxyProvider2<UserProvider, WorkoutProvider,
            BodyProvider>(
          create: (_) => BodyProvider(),
          update: (_, user, workouts, body) => body!
            ..update(
              historyVersion: workouts.historyVersion,
              weighInVersion: user.weighInVersion,
            ),
        ),
        // Lazy, but AppInitializer reads it at startup, before
        // UserProvider.initialize(). That is safe: the remembered duration is
        // read from the settings only when the picker opens, and a rest from
        // an earlier process comes back only through restore().
        ChangeNotifierProvider(
          create: (context) {
            final workouts = context.read<WorkoutProvider>();
            final user = context.read<UserProvider>();
            final controller = RestTimerController(
              settings:
                  UserProfileRestTimerSettings(user),
              scheduler: NotificationRestTimerScheduler(user),
              store: PrefsRestTimerStore(
                () => workouts.activeWorkout,
              ),
            );
            // The ongoing notification's buttons are handled on a throwaway
            // isolate and forwarded here over a port, so they need a live
            // controller to land on. Bound at construction because this
            // provider is the only thing that ever owns one.
            NotificationService.instance.onRestAction =
                (actionId) => applyRestNotificationAction(
                      controller,
                      actionId,
                      step: user.settings(RestSettings.steps).less,
                    );
            return controller;
          },
        ),
      ],
      // Only what the app as a whole depends on. The profile also changes when
      // a rest starts or a weight is logged, and every widget is under here.
      child: Selector<UserProvider, _Look>(
        selector: (_, user) => (
          locale: user.locale,
          themeMode: user.themeMode,
          accentLight: user.accentColorLight,
          accentDark: user.accentColorDark,
          highlightLight: user.highlightColorLight,
          highlightDark: user.highlightColorDark,
        ),
        builder: (context, look, child) {
          return MaterialApp(
            title: 'PlateLog',
            scrollBehavior: const PixelSnappedScrollBehavior(),
            navigatorObservers: [OpenPages.instance],
            // Generated from lib/l10n/*.arb (English and Italian). A null
            // locale follows the system, falling back to English.
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: look.locale,
            // Keeps the context-free locale (number format, notifications,
            // widget, PDF) in step with the one the app resolved.
            builder: (context, child) {
              AppLocale.update(Localizations.localeOf(context));
              // Under every screen, so the system navigation bar follows the
              // app's theme rather than the phone's (see systemBarStyle).
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: AppTheme.systemBarStyle(Theme.of(context).colorScheme),
                child: child!,
              );
            },
            // Custom colours are stored per brightness, so light and dark can
            // be tuned independently — the same accent rarely works in both.
            // Null values fall through to AppTheme's built-in palette.
            theme: AppTheme.light(
              accent: _colorOrNull(look.accentLight),
              highlight: _colorOrNull(look.highlightLight),
            ),
            darkTheme: AppTheme.dark(
              accent: _colorOrNull(look.accentDark),
              highlight: _colorOrNull(look.highlightDark),
            ),
            themeMode: look.themeMode,
            home: const AppInitializer(),
            debugShowCheckedModeBanner: false,
          );
        },
      ),
    );
  }
}

class AppInitializer extends StatefulWidget {
  const AppInitializer({super.key});

  @override
  State<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer>
    with WidgetsBindingObserver {
  bool _isInitialized = false;
  bool _hasError = false;
  DatabaseOpenFailure? _databaseFailure;

  /// The app itself is on screen, not the safe mode or the error: only then
  /// do the providers hold the lifter's data.
  bool get _isRunning =>
      _isInitialized && !_hasError && _databaseFailure == null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLocale.changes.addListener(_onLanguageChanged);
    // Defer initialization until after the first frame is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeApp();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppLocale.changes.removeListener(_onLanguageChanged);
    _user?.removeListener(_onProfileChanged);
    super.dispose();
  }

  /// The home-screen widget is a baked PNG, so it goes stale when the calendar
  /// day rolls over: its "today" column stops advancing. Caught cheaply here
  /// rather than with a background worker.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isRunning) {
      _refreshAfterResume();
    }
  }

  /// The day the heatmap was last read for. On a later one its "this week"
  /// count may be last week's, and Home and the widget both show it.
  int _heatmapDay = epochDay(DateTime.now());

  Future<void> _refreshAfterResume() async {
    final today = epochDay(DateTime.now());
    if (today != _heatmapDay) {
      _heatmapDay = today;
      context.read<CoachProvider>().checkDayRollover();
      context.read<BodyProvider>().checkDayRollover();
      await context.read<ProgressProvider>().loadHeatmapData();
    }
    _refreshHomeWidget();
  }

  UserProvider? _user;

  /// The theme and the weekly goal are in the widget's image too.
  Object? _widgetSettings;

  void _onProfileChanged() {
    final user = _user!;
    final isMinor = user.body.isMinorIn(DateTime.now().year);
    if (isMinor != _shortcutsForMinor) {
      _shortcutsForMinor = isMinor;
      _publishShortcuts();
    }
    final settings = (
      user.themeMode,
      user.weeklyWorkoutGoal,
      user.accentColorLight,
      user.accentColorDark,
      user.highlightColorLight,
      user.highlightColorDark,
    );
    if (settings == _widgetSettings) return;
    _widgetSettings = settings;
    if (_isRunning) _refreshHomeWidget();
  }

  /// Whom the shortcuts on the icon were last set for.
  bool? _shortcutsForMinor;

  void _publishShortcuts() {
    if (!_isRunning) return;
    unawaited(AppLinks.publishShortcuts(
      AppLocale.l10n,
      food: !_user!.body.isMinorIn(DateTime.now().year),
    ));
  }

  /// The widget image, the reminders' text and the shortcuts are baked in one
  /// language, so a language change (in Settings or the system) redoes them.
  void _onLanguageChanged() {
    if (!_isRunning || !mounted) return;
    _publishShortcuts();
    _refreshHomeWidget();
    unawaited(context.read<UserProvider>().syncReminders());
  }

  void _refreshHomeWidget() {
    if (!mounted) return;
    final userProvider = context.read<UserProvider>();
    final progressProvider = context.read<ProgressProvider>();
    unawaited(HomeWidgetService.refresh(
      workoutDays: progressProvider.workoutDates.toSet(),
      workoutsThisWeek: progressProvider.workoutsThisWeek,
      weeklyGoal: userProvider.weeklyWorkoutGoal,
      themeMode: userProvider.themeMode,
      accentLight: userProvider.accentColorLight,
      accentDark: userProvider.accentColorDark,
      highlightLight: userProvider.highlightColorLight,
      highlightDark: userProvider.highlightColorDark,
    ));
  }

  Future<void> _initializeApp() async {
    try {
      // Initialize all providers
      final userProvider = context.read<UserProvider>();
      final exerciseProvider = context.read<ExerciseProvider>();
      final workoutProvider = context.read<WorkoutProvider>();
      final progressProvider = context.read<ProgressProvider>();
      final restTimer = context.read<RestTimerController>();

      // The database first: the providers swallow their own load errors, so
      // a failed upgrade would otherwise start an empty-looking app that
      // retries the migration on every query.
      try {
        await DatabaseHelper().database;
      } on DatabaseOpenFailure catch (failure) {
        if (!mounted) return;
        setState(() {
          _databaseFailure = failure;
          _isInitialized = true;
        });
        FlutterNativeSplash.remove();
        return;
      }

      // A restore, clear, undo, merge or coach reset the app was killed in
      // the middle of is finished before any provider reads the data.
      await BackupService.resumeInterrupted();

      // Stored record flags from an older rule, redone once before any
      // provider reads them (P2-M4). A failure only leaves the old flags.
      try {
        await WorkoutRepository()
            .ensureRecordRuleCurrent(await SharedPreferences.getInstance());
      } catch (e) {
        debugPrint('Record flags not recalculated: $e');
      }

      // UserProvider first, on its own: it holds the persisted Progress date
      // range, and ProgressProvider needs that before it loads anything —
      // inside a Future.wait the order isn't guaranteed, so the range would
      // sometimes arrive after the first load had already used the default.
      await userProvider.initialize();
      if (_user == null) {
        _user = userProvider..addListener(_onProfileChanged);
        _onProfileChanged();
      }
      // The channels, the reminders and the widget below are written in this
      // language, and may be before MaterialApp has built with it.
      AppLocale.update(
        userProvider.locale ??
            basicLocaleListResolution(
              WidgetsBinding.instance.platformDispatcher.locales,
              AppLocalizations.supportedLocales,
            ),
      );

      await Future.wait([
        exerciseProvider.initialize(),
        workoutProvider.initialize(),
        progressProvider.initialize(
          savedDateRange: userProvider.progressDateRange,
        ),
      ]);

      // Home needn't read it again as it comes up.
      progressProvider.heatmapIsOf(
        history: workoutProvider.historyVersion,
        library: exerciseProvider.exercises,
      );

      // A rest the killed process left goes on, now that the workout it
      // belongs to is known and before the first screen shows it.
      await restTimer.restore();

      // The notification channels are set up here too, not awaited: that must
      // not delay the splash coming down. NotificationService swallows its own
      // failures, so a device that refuses to create the channel can't land
      // the user on the "Failed to initialize app" screen over a feature they
      // may never use.
      //
      // After the first frame, not before it: decoding the time zones holds
      // this isolate up.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A process killed mid-rest leaves its ongoing notification and its
        // "Rest done" alarm behind: both go (roadmap N4). The app is on
        // screen now, so a rest that goes on is announced by the chime.
        unawaited(NotificationService.instance
            .initialize()
            .then((_) => restTimer.clearLeftovers()));

        // Re-applied every launch rather than trusted from last time: it
        // picks up a timezone change, and it costs nothing when nothing
        // changed. syncReminders awaits the initialize above itself.
        unawaited(userProvider.syncReminders());
      });

      // Same treatment for the home-screen widget: renders a PNG, so it must
      // not sit between the user and the first frame. Refreshing here also
      // means an image exists before the user can add the widget at all —
      // otherwise it can only ever show its placeholder.
      _refreshHomeWidget();

      if (!mounted) return;
      setState(() {
        _isInitialized = true;
      });
      _publishShortcuts();

      // Remove splash screen when initialization is complete
      FlutterNativeSplash.remove();
    } catch (e) {
      debugPrint('Error initializing app: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isInitialized = true;
      });
      
      // Remove splash screen even if there's an error
      FlutterNativeSplash.remove();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(AppLocalizations.of(context).appLoading),
            ],
          ),
        ),
      );
    }

    final databaseFailure = _databaseFailure;
    if (databaseFailure != null) {
      return SafeModeScreen(
        failure: databaseFailure,
        onRetry: () {
          setState(() {
            _isInitialized = false;
            _databaseFailure = null;
          });
          _initializeApp();
        },
      );
    }

    if (_hasError) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 64,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).appInitFailed,
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(AppLocalizations.of(context).appInitRestart),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _isInitialized = false;
                    _hasError = false;
                  });
                  _initializeApp();
                },
                child: Text(AppLocalizations.of(context).commonRetry),
              ),
            ],
          ),
        ),
      );
    }

    return const ExactAlarmPrompt(
      child: HabitsWidgetSync(child: HomeScreen()),
    );
  }
}

/// Stored theme colours are nullable ARGB ints — null means "use the built-in
/// palette", which is what AppTheme already does with a null [Color].
Color? _colorOrNull(int? value) => value == null ? null : Color(value);

/// Backs the rest timer's remembered duration with the `user_profiles` row,
/// the same place every other preference lives.
///
/// The adapter sits here, in the wiring, rather than in either provider:
/// RestTimerController stays independent of how it is persisted (so it is
/// constructible with an in-memory fake in tests), and UserProvider stays
/// unaware that a rest timer exists.
class UserProfileRestTimerSettings implements RestTimerSettings {
  const UserProfileRestTimerSettings(this._userProvider);

  final UserProvider _userProvider;

  @override
  Duration read() => _userProvider.restTimerDuration;

  @override
  Future<void> write(Duration duration) =>
      _userProvider.updateRestTimerDuration(duration);

  @override
  bool get soundEnabled => _userProvider.restSounds;

  @override
  bool get vibrationEnabled => _userProvider.restVibrates;
}

/// Hands the controller's notification decisions to the OS, the way the lifter
/// wants them (`RestSettings`).
class NotificationRestTimerScheduler implements RestTimerScheduler {
  const NotificationRestTimerScheduler(this._user);

  final UserProvider _user;

  @override
  Future<void> schedule(DateTime at) =>
      NotificationService.instance.scheduleRestComplete(
        at,
        sound: _user.restSounds,
        vibration: _user.restVibrates,
      );

  @override
  Future<void> cancel() => NotificationService.instance.cancelRestComplete();

  @override
  Future<void> ensurePermissions() =>
      NotificationService.instance.ensurePermissions();

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) =>
      _user.settings(RestSettings.ongoing)
          ? NotificationService.instance.showRestOngoing(
              running: running,
              endTime: endTime,
              remaining: remaining,
              step: _user.settings(RestSettings.steps).less,
            )
          : hideOngoing();

  @override
  Future<void> hideOngoing() =>
      NotificationService.instance.cancelRestOngoing();

  @override
  Future<RestAlertProblem?> alertProblem() async {
    final service = NotificationService.instance;
    // Null is "can't be told": no reason to worry the lifter.
    if (await service.notificationsAllowed() == false) {
      return RestAlertProblem.blocked;
    }
    return await service.refreshExactAlarmCapability()
        ? null
        : RestAlertProblem.late;
  }

  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) =>
      switch (problem) {
        RestAlertProblem.blocked =>
          NotificationService.instance.openNotificationSettings(),
        RestAlertProblem.late =>
          NotificationService.instance.openExactAlarmSettings(),
      };
}

/// Turns a tapped notification button back into a timer control.
///
/// This mapping lives here rather than in either half it joins:
/// [NotificationService] has no business knowing what a rest timer is, and
/// [RestTimerController] is kept free of notification imports so it stays
/// constructible in a plain unit test.
///
/// "−" deliberately inherits [RestTimerController.adjust]'s behaviour of
/// ending a rest that it would take below zero, because that is exactly what
/// the modal's own button does.
void applyRestNotificationAction(
  RestTimerController controller,
  String actionId, {
  required int step,
}) {
  switch (actionId) {
    case NotificationService.restPauseActionId:
      controller.pause();
    case NotificationService.restResumeActionId:
      controller.resume();
    case NotificationService.restLessActionId:
      controller.adjust(Duration(seconds: -step));
    case NotificationService.restMoreActionId:
      controller.adjust(Duration(seconds: step));
  }
}
