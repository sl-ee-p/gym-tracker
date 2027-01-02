import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder_schedule.dart';
import '../theme/app_theme.dart';
import '../utils/rest_duration_format.dart';
import '../l10n/app_locale.dart';

/// The name the main isolate's action port is registered under.
///
/// Top-level because both sides need it and one of them is not an instance of
/// anything: the tap handler runs on a throwaway isolate with no access to
/// [NotificationService.instance].
const String _restActionPortName = 'gym_app/rest_timer_action';

/// Receives a tap on one of the ongoing notification's buttons.
///
/// This does *not* run in the app. `ActionBroadcastReceiver` starts a separate,
/// short-lived `FlutterEngine` for every tap on an action whose
/// `showsUserInterface` is false — even when the app is in the foreground — so
/// this executes on an isolate that shares no memory with the running app and
/// cannot see the rest timer. All it can do is forward the id over a named port
/// and let the live isolate act on it.
///
/// A null lookup means the app isn't alive. That is the accepted outcome of
/// having no foreground service: the tap is dropped, and the rest goes on as it
/// was when the app is opened.
@pragma('vm:entry-point')
void restNotificationActionCallback(NotificationResponse response) {
  final actionId = response.actionId;
  if (actionId == null) return;
  IsolateNameServer.lookupPortByName(_restActionPortName)?.send(actionId);
}

/// The two notifications this app posts.
///
/// **The alert** — "your rest is over" — exists because the in-app chime
/// physically cannot fire while the app is backgrounded: frames stop, so the
/// countdown is only noticed on resume, by which point the rest is long over.
/// An OS alarm survives that, and survives the process being killed.
///
/// **The ongoing notification** is a control surface, not an alert: while the
/// app is backgrounded and a rest is running or paused, it counts down live
/// and carries less / Pause·Resume / more buttons that drive the real timer.
/// It stays down while the app is foregrounded, where the in-app modal/header
/// pill already fills that role. It is tied to the live app — deliberately,
/// since there is no foreground service — so if the process is killed its
/// countdown goes on but its buttons do nothing until the app is opened, which
/// brings the rest back ([RestTimerController.restore]).
///
/// The two are separate ids on separate channels because a channel's importance
/// and sound are immutable once created: the alert has to shout (max
/// importance, custom sound), and something permanent in the shade must never
/// shout at all.
///
/// Every method swallows its own failures. A notification that can't be posted
/// must never break starting or stopping a rest timer; the in-app chime and
/// controls are still there whenever the app is open.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _restTimerId = 1001;
  static const int _restOngoingId = 1002;

  static const String _channelId = 'rest_timer';
  static String get _channelName => AppLocale.l10n.notifChannelRest;
  static String get _channelDescription => AppLocale.l10n.notifChannelRestBody;

  // Separate channels because Android fixes a channel's sound when it is
  // created: the sound setting can only choose which channel to post to.
  static const String _silentChannelId = 'rest_timer_silent';
  static String get _silentChannelName => AppLocale.l10n.notifChannelRestSilent;

  // The same for vibration. These two come into being with the first alert
  // that needs them: few lifters ever will, and every channel is one more line
  // in the system's settings.
  static const String _noVibrationChannelId = 'rest_timer_no_vibration';
  static const String _quietChannelId = 'rest_timer_quiet';

  static const String _ongoingChannelId = 'rest_timer_ongoing';
  static String get _ongoingChannelName => AppLocale.l10n.notifChannelOngoing;
  static String get _ongoingChannelDescription =>
      AppLocale.l10n.notifChannelOngoingBody;

  static const String _reminderChannelId = 'reminders';
  static String get _reminderChannelName => AppLocale.l10n.notifChannelReminders;
  static String get _reminderChannelDescription =>
      AppLocale.l10n.notifChannelRemindersBody;

  static const String _silentReminderChannelId = 'reminders_silent';
  static String get _silentReminderChannelName =>
      AppLocale.l10n.notifChannelRemindersSilent;

  /// Reminder ids are base + ISO weekday, so each weekday is its own
  /// repeating notification and can be cancelled on its own.
  static const int _workoutReminderBaseId = 2000;
  static const int _weighInReminderBaseId = 2100;
  static const int _habitReminderBaseId = 2200;

  /// Ids of the ongoing notification's buttons. Part of this class's public
  /// contract rather than an implementation detail: they cross a broadcast
  /// receiver and an isolate boundary as bare strings, and the app's wiring
  /// maps them back onto timer controls.
  /// Less and more say nothing of how much: that is the lifter's to set.
  static const String restLessActionId = 'rest_less';
  static const String restPauseActionId = 'rest_pause';
  static const String restResumeActionId = 'rest_resume';
  static const String restMoreActionId = 'rest_more';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _permissionRequested = false;

  /// Whether exact alarms are allowed. Re-checked on resume, because the
  /// Android 12/13 permission request opens a settings screen and returns
  /// immediately with the *old* value.
  bool _exactAlarmsAllowed = false;

  /// Whether reminders scheduled from now on make a sound. Kept current by
  /// UserProvider, since this service knows nothing about the profile.
  bool soundEnabled = true;

  ReceivePort? _actionPort;

  /// Which request for the rest alarm, and for the ongoing notification, is
  /// the latest. The timer does not wait for one before making the next, so
  /// each checks after every await that it has not been overtaken: otherwise
  /// a rest skipped while its alarm is being set would still ring.
  int _restAlarmRequest = 0;
  int _restOngoingRequest = 0;

  /// The last [syncReminders] call, which the next one waits for: two at once
  /// would mix their cancels and schedules.
  Future<void> _reminderSync = Future.value();

  /// In flight or completed [initialize] call.
  ///
  /// [_syncNotification] fires the alarm and the ongoing notification
  /// concurrently, so on the very first rest two callers reach here at once.
  /// Without this they would both run the whole body, and the stale-notification
  /// sweep below could land *after* the other had already posted a live one.
  Future<void>? _initializing;

  /// Invoked on the main isolate with the id of a tapped notification button.
  ///
  /// Set by the app's wiring, which owns the mapping from an id to a timer
  /// control; this service deliberately knows nothing about the timer. Null
  /// until then, and in tests.
  void Function(String actionId)? onRestAction;

  Future<void> initialize() {
    final pending = _initializing;
    if (pending != null) return pending;
    return _initializing = _initialize();
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      await _setLocalTimezone();

      _bindActionPort();

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_rest_timer'),
          // All false: permission is asked for at the moment the user starts
          // their first rest, where it has obvious context, rather than in a
          // launch-time prompt that gets reflexively denied.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _onNotificationResponse,
        // Registered so the plugin stores a callback handle for the isolate
        // that `ActionBroadcastReceiver` spins up. Without this, the buttons
        // render and dispatch nothing.
        onDidReceiveBackgroundNotificationResponse:
            restNotificationActionCallback,
      );

      // Created eagerly: a channel's importance and sound are immutable once
      // it exists, and this way the user can find and tune it in system
      // settings before their first rest rather than after.
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('timer_complete'),
          enableVibration: true,
        ),
      );

      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _silentChannelId,
          _silentChannelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: false,
          enableVibration: true,
        ),
      );

      // Low, silent, and separate from the alert channel above. This one is
      // re-posted on every pause, resume, less and more; on a max-importance
      // channel each of those would be a heads-up banner with an alarm sound.
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _ongoingChannelId,
          _ongoingChannelName,
          description: _ongoingChannelDescription,
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
        ),
      );

      // Default importance: a reminder should show up in the shade and make
      // its sound, but it isn't an alarm and shouldn't pop over whatever is
      // on screen the way the rest-complete alert does.
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _reminderChannelId,
          _reminderChannelName,
          description: _reminderChannelDescription,
          importance: Importance.defaultImportance,
        ),
      );

      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _silentReminderChannelId,
          _silentReminderChannelName,
          description: _reminderChannelDescription,
          importance: Importance.defaultImportance,
          playSound: false,
        ),
      );

      // Anything left under the ongoing id was posted by a previous process:
      // this one posts nothing before it has got through here. It matters
      // because that notification is deliberately not swipeable — without
      // this sweep, a rest interrupted by the app being killed would strand it
      // in the shade with dead buttons.
      await _plugin.cancel(id: _restOngoingId);

      await refreshExactAlarmCapability();
      _initialized = true;
    } catch (e) {
      debugPrint('Error initializing notifications: $e');
      // Dropped so a later call retries: a half-initialised plugin posts
      // nothing, and the next rest is a perfectly good moment to try again.
      _initializing = null;
    }
  }

  /// Points `tz.local` at the device's zone. It defaults to UTC, which was
  /// fine while every schedule was a relative offset (the rest timer), but a
  /// weekly "18:00" reminder is wall-clock and needs the real zone — or it
  /// fires at 18:00 UTC and drifts an hour at each DST change.
  Future<void> _setLocalTimezone() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      // Unknown zone names do happen on some devices. UTC keeps the rest
      // timer correct; only reminders are affected.
      debugPrint('Could not resolve the local timezone: $e');
    }
  }

  /// Schedules the weekly reminders to match [workout] and [weighIn],
  /// replacing whatever was scheduled before. Safe to call repeatedly — at
  /// startup, after a setting changes, after a restore.
  ///
  /// Inexact on purpose: a reminder a few minutes late is fine, and exact
  /// alarms need a permission the user may have (rightly) refused.
  Future<void> syncReminders({
    required ReminderSchedule workout,
    required ReminderSchedule weighIn,
    required ReminderSchedule habits,
  }) =>
      _reminderSync = _reminderSync.then((_) =>
          _syncReminders(workout: workout, weighIn: weighIn, habits: habits));

  Future<void> _syncReminders({
    required ReminderSchedule workout,
    required ReminderSchedule weighIn,
    required ReminderSchedule habits,
  }) async {
    try {
      if (!_initialized) await initialize();
      for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
        await _plugin.cancel(id: _workoutReminderBaseId + day);
        await _plugin.cancel(id: _weighInReminderBaseId + day);
        await _plugin.cancel(id: _habitReminderBaseId + day);
      }
      await _scheduleWeekly(
        schedule: workout,
        baseId: _workoutReminderBaseId,
        title: AppLocale.l10n.notifWorkoutTitle,
        body: AppLocale.l10n.notifWorkoutBody,
      );
      await _scheduleWeekly(
        schedule: weighIn,
        baseId: _weighInReminderBaseId,
        title: AppLocale.l10n.notifWeighInTitle,
        body: AppLocale.l10n.notifWeighInBody,
      );
      await _scheduleWeekly(
        schedule: habits,
        baseId: _habitReminderBaseId,
        title: AppLocale.l10n.notifHabitsTitle,
        body: AppLocale.l10n.notifHabitsBody,
      );
    } catch (e) {
      debugPrint('Error scheduling reminders: $e');
    }
  }

  Future<void> _scheduleWeekly({
    required ReminderSchedule schedule,
    required int baseId,
    required String title,
    required String body,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    for (final day in schedule.days) {
      final next = schedule.nextOccurrence(now, day);
      await _plugin.zonedSchedule(
        id: baseId + day,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime(
            tz.local, next.year, next.month, next.day, next.hour, next.minute),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            soundEnabled ? _reminderChannelId : _silentReminderChannelId,
            soundEnabled ? _reminderChannelName : _silentReminderChannelName,
            channelDescription: _reminderChannelDescription,
            playSound: soundEnabled,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: soundEnabled,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        // Repeats every week on this weekday at this local time.
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Opens the main isolate's end of the channel that
  /// [restNotificationActionCallback] sends to.
  void _bindActionPort() {
    // A hot restart leaves the previous mapping in place, and
    // registerPortWithName refuses to overwrite an existing name.
    IsolateNameServer.removePortNameMapping(_restActionPortName);
    _actionPort?.close();

    final port = ReceivePort();
    _actionPort = port;
    IsolateNameServer.registerPortWithName(port.sendPort, _restActionPortName);
    port.listen((dynamic message) {
      if (message is String) onRestAction?.call(message);
    });
  }

  /// Fires when a notification the user tapped brought the app forward. Action
  /// buttons normally arrive over the port instead — they never show the UI —
  /// but an id landing here is still an id worth applying.
  void _onNotificationResponse(NotificationResponse response) {
    final actionId = response.actionId;
    if (actionId != null) onRestAction?.call(actionId);
  }

  /// Asks for notification permission, once, the first time a rest starts.
  /// Never awaited by the caller — a permission dialog must not delay a timer.
  Future<void> ensurePermissions() async {
    if (_permissionRequested) return;
    _permissionRequested = true;
    try {
      await _android?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: false, sound: true);
      await refreshExactAlarmCapability();
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
    }
  }

  /// Asks for permission to post notifications, for turning on a reminder.
  /// Like [ensurePermissions] it leaves exact alarms alone: that request
  /// throws the user out to a system settings screen, so only a button makes
  /// it ([openExactAlarmSettings]): in the rest timer's sheet, and in the
  /// question asked once (ExactAlarmPrompt).
  Future<void> requestNotificationPermission() async {
    if (!_initialized) await initialize();
    try {
      await _android?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: false, sound: true);
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
    }
  }

  /// Whether Android lets this app post notifications, or null when that
  /// can't be told. Asks the lifter nothing.
  Future<bool?> notificationsAllowed() async {
    try {
      return await _android?.areNotificationsEnabled();
    } catch (e) {
      debugPrint('Error checking notification permission: $e');
      return null;
    }
  }

  /// The app's page in the system's notification settings: once refused,
  /// Android no longer shows the permission dialog.
  Future<void> openNotificationSettings() async {
    try {
      await _android?.openAppNotificationSettings();
    } catch (e) {
      debugPrint('Error opening notification settings: $e');
    }
  }

  /// The system's "Alarms & reminders" switch for the app.
  Future<void> openExactAlarmSettings() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Error opening the exact alarm setting: $e');
    }
  }

  Future<bool> refreshExactAlarmCapability() async {
    try {
      _exactAlarmsAllowed =
          await _android?.canScheduleExactNotifications() ?? false;
    } catch (e) {
      debugPrint('Error checking exact alarm permission: $e');
      _exactAlarmsAllowed = false;
    }
    return _exactAlarmsAllowed;
  }

  Future<void> scheduleRestComplete(
    DateTime at, {
    required bool sound,
    required bool vibration,
  }) async {
    final request = ++_restAlarmRequest;
    if (!_initialized) await initialize();

    // Re-checked every time rather than trusted from initialize(): on Android
    // 12/13 requestExactAlarmsPermission opens a settings screen and returns
    // immediately with the stale value, so the grant only becomes visible
    // later. This is the last moment before it matters.
    await refreshExactAlarmCapability();
    if (request != _restAlarmRequest) return;

    // Measured here, after the awaits, which can take a moment.
    final delay = at.difference(DateTime.now());
    if (delay <= Duration.zero) return;

    final l10n = AppLocale.l10n;
    final (channelId, channelName) = switch ((sound, vibration)) {
      (true, true) => (_channelId, _channelName),
      (false, true) => (_silentChannelId, _silentChannelName),
      (true, false) => (_noVibrationChannelId, l10n.notifChannelRestNoVibration),
      (false, false) => (_quietChannelId, l10n.notifChannelRestQuiet),
    };
    try {
      await _plugin.zonedSchedule(
        id: _restTimerId,
        title: AppLocale.l10n.notifRestDone,
        body: AppLocale.l10n.notifRestDoneBody,
        // No flutter_timezone dependency: every instant scheduled here is a
        // relative offset of at most 15 minutes from now, so adding the delta
        // to tz.now() gives the correct absolute instant whatever tz.local
        // happens to be. The zone would only matter for rendering a calendar
        // date, which this notification never does.
        scheduledDate: tz.TZDateTime.now(tz.local).add(delay),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: _channelDescription,
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            sound: sound
                ? const RawResourceAndroidNotificationSound('timer_complete')
                : null,
            playSound: sound,
            enableVibration: vibration,
            autoCancel: true,
            visibility: NotificationVisibility.public,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: false,
            presentSound: sound,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
        // allowWhileIdle is the point: a plain exact alarm is still deferred
        // by Doze, and a phone in a pocket with the screen off is exactly the
        // situation this notification exists for. Falls back to inexact when
        // the user hasn't granted the exact-alarm permission — that can drift
        // by minutes, which is worse than exact but far better than throwing.
        androidScheduleMode: _exactAlarmsAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        // Absolute, not wall-clock: a rest is an interval from now, so it
        // must not shift if the device crosses a timezone or a DST boundary
        // mid-countdown. This used to be spelled
        // `uiLocalNotificationDateInterpretation: absoluteTime`; v22 removed
        // the parameter because absolute is now the only interpretation, so
        // the behaviour this comment describes is the default rather than a
        // choice. Kept as a note so nobody "restores" wall-clock scheduling.
      );
    } catch (e) {
      debugPrint('Error scheduling rest notification: $e');
    }
  }

  /// Cancels a pending alarm *and* dismisses an already-posted notification
  /// from the shade. Both are wanted: stopping a timer should clear a stale
  /// "Rest complete" the user never tapped.
  Future<void> cancelRestComplete() async {
    _restAlarmRequest++;
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _restTimerId);
    } catch (e) {
      debugPrint('Error cancelling rest notification: $e');
    }
  }

  /// Posts, or updates in place, the notification that mirrors a live rest.
  ///
  /// Android-only in effect: iOS has no ongoing-notification concept and every
  /// detail below sits in the Android block. Left unconditional rather than
  /// platform-branched because the caller is the timer, which has no business
  /// knowing the platform.
  Future<void> showRestOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
    required int step,
  }) async {
    final request = ++_restOngoingRequest;
    if (!_initialized) await initialize();
    if (request != _restOngoingRequest) return;
    // Over already: with no time left the timeout below would not take the
    // notification down, and its chronometer would count past zero.
    if (running && remaining.inMilliseconds <= 0) return cancelRestOngoing();

    try {
      await _plugin.show(
        id: _restOngoingId,
        title: running ? AppLocale.l10n.notifResting : AppLocale.l10n.notifRestPaused,
        // Running needs no body: the countdown is the chronometer, and text
        // here would be a second, frozen copy of it.
        body: running
            ? null
            : AppLocale.l10n.notifRestLeft(
                formatRestDuration(remaining, roundUp: true),
              ),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _ongoingChannelId,
            _ongoingChannelName,
            channelDescription: _ongoingChannelDescription,
            importance: Importance.low,
            priority: Priority.low,
            category: AndroidNotificationCategory.stopwatch,
            // The whole point of this notification: not swipeable, and not
            // dismissed by a tap on it or on one of its own buttons.
            ongoing: true,
            autoCancel: false,
            playSound: false,
            enableVibration: false,
            // Tints the whole card with the app's brand colour instead of the
            // default flat grey — the single visual difference between "some
            // notification" and "this app's timer". AppTheme.defaultAccent
            // rather than the user's live theme, so this service stays
            // decoupled from UserProvider for one cosmetic touch.
            colorized: true,
            color: AppTheme.defaultAccent,
            // Every state change re-posts this same id. Without this, Android
            // treats each re-post as a fresh notification to announce.
            onlyAlertOnce: true,
            visibility: NotificationVisibility.public,
            // The countdown is drawn by the system from [when], which is why
            // nothing here has to re-post once a second to keep it honest.
            //
            // A chronometer cannot be frozen, so a paused rest drops it and
            // states the remaining time as text instead — correct precisely
            // because a paused timer doesn't move.
            showWhen: running,
            when: running ? endTime?.millisecondsSinceEpoch : null,
            usesChronometer: running,
            chronometerCountDown: running,
            // The second half of the not-swipeable bargain. If this process
            // dies mid-rest, nothing is left to take the notification down and
            // the user cannot swipe it away, so the OS is asked to drop it on
            // its own. Every state change re-posts and so re-arms this, which
            // is why a running rest can use the exact remaining time while a
            // paused one — with no end time to reason from — gets an hour.
            // No grace period: a chronometer keeps counting past zero (-0:30…)
            // for as long as the notification stays up, so it must go the
            // moment the rest ends, leaving the alert to announce it.
            timeoutAfter: running
                ? remaining.inMilliseconds
                : const Duration(hours: 1).inMilliseconds,
            actions: _restActions(running: running, step: step),
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error posting ongoing rest notification: $e');
    }
  }

  /// The three buttons, mirroring the modal's controls. Three is the practical
  /// Android limit, so the modal's "change time" and its larger pair are left
  /// out; pause/resume is one slot that swaps label with the phase, exactly as
  /// the modal's toggle does.
  ///
  /// `cancelNotification: false` on all of them is load-bearing — it defaults
  /// to true, which would tear the notification down on the first tap.
  /// `showsUserInterface: false` is what keeps a tap from hauling the app
  /// into the foreground; it is also what routes the tap to
  /// [restNotificationActionCallback] rather than to the running app.
  ///
  /// [step] is in seconds.
  List<AndroidNotificationAction> _restActions({
    required bool running,
    required int step,
  }) =>
      <AndroidNotificationAction>[
        AndroidNotificationAction(
          restLessActionId,
          '-${step}s',
          showsUserInterface: false,
          cancelNotification: false,
        ),
        if (running)
          AndroidNotificationAction(
            restPauseActionId,
            AppLocale.l10n.notifPause,
            showsUserInterface: false,
            cancelNotification: false,
          )
        else
          AndroidNotificationAction(
            restResumeActionId,
            AppLocale.l10n.notifResume,
            showsUserInterface: false,
            cancelNotification: false,
          ),
        AndroidNotificationAction(
          restMoreActionId,
          '+${step}s',
          showsUserInterface: false,
          cancelNotification: false,
        ),
      ];

  /// Takes the ongoing notification down. Called for every phase that isn't a
  /// live rest, "completed" included — at that point the alert is the thing
  /// with something to say.
  Future<void> cancelRestOngoing() async {
    _restOngoingRequest++;
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _restOngoingId);
    } catch (e) {
      debugPrint('Error cancelling ongoing rest notification: $e');
    }
  }
}
