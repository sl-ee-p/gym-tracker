// The countdown maths, phase transitions and notification-scheduling
// invariant of RestTimerController.
//
// The whole reason the controller exists is that it must be correct without
// anything having ticked — the widget that used to own the timer is unmounted
// whenever you leave the Workout tab, and Dart timers are suspended while the
// app is backgrounded. So most of these tests advance a fake clock and assert
// the state read back, deliberately never letting the real ticker run.

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';

class _FakeAlerts implements RestTimerAlerts {
  int chimes = 0;
  int haptics = 0;
  bool disposed = false;

  bool chimeFails = false;

  @override
  Future<void> chime() async {
    if (chimeFails) throw StateError('no audio focus');
    chimes++;
  }

  @override
  void haptic() => haptics++;

  @override
  void dispose() => disposed = true;
}

class _FakeSettings implements RestTimerSettings {
  Duration stored = const Duration(seconds: 90);

  int writes = 0;

  @override
  Duration read() => stored;

  @override
  Future<void> write(Duration duration) async {
    stored = duration;
    writes++;
  }

  @override
  bool soundEnabled = true;

  @override
  bool vibrationEnabled = true;
}

class _FakeScheduler implements RestTimerScheduler {
  int permissionRequests = 0;

  @override
  Future<void> ensurePermissions() async => permissionRequests++;

  DateTime? scheduledFor;
  int schedules = 0;
  int cancels = 0;

  @override
  Future<void> schedule(DateTime at) async {
    scheduledFor = at;
    schedules++;
  }

  @override
  Future<void> cancel() async {
    scheduledFor = null;
    cancels++;
  }

  bool? ongoingRunning;
  Duration? ongoingRemaining;
  int ongoingShows = 0;
  int ongoingHides = 0;

  @override
  Future<void> showOngoing({
    required bool running,
    required DateTime? endTime,
    required Duration remaining,
  }) async {
    ongoingRunning = running;
    ongoingRemaining = remaining;
    ongoingShows++;
  }

  @override
  Future<void> hideOngoing() async {
    ongoingRunning = null;
    ongoingRemaining = null;
    ongoingHides++;
  }

  RestAlertProblem? problem;
  final List<RestAlertProblem> solved = [];

  @override
  Future<RestAlertProblem?> alertProblem() async => problem;

  @override
  Future<void> solveAlertProblem(RestAlertProblem problem) async =>
      solved.add(problem);
}

/// What the disk holds: text, so nothing is shared with the process that
/// wrote it.
class _FakeStore implements RestTimerStore {
  String? disk;
  int writes = 0;

  @override
  Future<SavedRest?> read() async {
    final text = disk;
    return text == null
        ? null
        : SavedRest.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  @override
  Future<void> write(SavedRest? rest) async {
    disk = rest == null ? null : jsonEncode(rest.toJson());
    writes++;
  }
}

void main() {
  // The controller registers itself as a WidgetsBindingObserver.
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime clock;
  late _FakeAlerts alerts;
  late _FakeSettings settings;
  late _FakeScheduler scheduler;
  late _FakeStore store;
  late RestTimerController controller;

  setUp(() {
    store = _FakeStore();
    clock = DateTime(2026, 9, 4, 10, 0, 0);
    alerts = _FakeAlerts();
    settings = _FakeSettings();
    scheduler = _FakeScheduler();
    controller = RestTimerController(
      alerts: alerts,
      settings: settings,
      scheduler: scheduler,
      store: store,
      now: () => clock,
    );
  });

  tearDown(() => controller.dispose());

  void advance(Duration by) => clock = clock.add(by);

  group('countdown', () {
    test("the phone's clock set back doesn't lengthen it", () {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(hours: -1));
      expect(controller.remaining, const Duration(seconds: 90));
      expect(controller.progress, 0);
    });

    test('starts running with the full duration remaining', () {
      controller.start(const Duration(seconds: 90));

      expect(controller.phase, RestTimerPhase.running);
      expect(controller.remaining, const Duration(seconds: 90));
      expect(controller.totalDuration, const Duration(seconds: 90));
      expect(controller.progress, 0);
    });

    test('remaining is correct after time passes with no tick at all', () {
      // The property the whole design hangs on: no ticker has run here, which
      // is exactly the situation after a tab switch or a spell backgrounded.
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 40));

      expect(controller.remaining, const Duration(seconds: 50));
      expect(controller.progress, closeTo(40 / 90, 0.0001));
    });

    test('remaining never goes negative once the end time has passed', () {
      controller.start(const Duration(seconds: 30));
      advance(const Duration(minutes: 5));

      expect(controller.remaining, Duration.zero);
      expect(controller.progress, 1.0);
    });

    test('the short rest of a superset can be under the picker’s least', () {
      controller.start(const Duration(seconds: 10), remember: false);
      expect(controller.totalDuration, const Duration(seconds: 10));
      controller.start(const Duration(seconds: 1), remember: false);
      expect(controller.totalDuration, const Duration(seconds: 10));
    });

    test('clamps the requested duration to the allowed range', () {
      controller.start(const Duration(seconds: 1));
      expect(controller.totalDuration, RestTimerController.minDuration);

      controller.stop();
      controller.start(const Duration(hours: 1));
      expect(controller.totalDuration, RestTimerController.maxDuration);
    });
  });

  test('what keeps the alert from coming is asked again on the way back',
      () async {
    scheduler.problem = RestAlertProblem.late;
    await controller.refreshAlertProblem();
    expect(controller.alertProblem, RestAlertProblem.late);

    controller.solveAlertProblem();
    expect(scheduler.solved, [RestAlertProblem.late]);

    // Allowed in the system's settings, then back to the app.
    scheduler.problem = null;
    controller.didChangeAppLifecycleState(AppLifecycleState.paused);
    controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(controller.alertProblem, isNull);
  });

  group('pause and resume', () {
    test('pause freezes remaining while the clock keeps moving', () {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 30));
      controller.pause();

      advance(const Duration(seconds: 45));

      expect(controller.phase, RestTimerPhase.paused);
      expect(controller.remaining, const Duration(seconds: 60));
    });

    test('resume continues from where it was paused, not from wall time', () {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 30));
      controller.pause();
      advance(const Duration(seconds: 45));
      controller.resume();

      expect(controller.phase, RestTimerPhase.running);
      expect(controller.remaining, const Duration(seconds: 60));

      advance(const Duration(seconds: 10));
      expect(controller.remaining, const Duration(seconds: 50));
    });
  });

  group('adjust', () {
    test('extending past the original total stretches the ring', () {
      controller.start(const Duration(seconds: 60));
      advance(const Duration(seconds: 10));
      controller.adjust(const Duration(seconds: 30));

      expect(controller.remaining, const Duration(seconds: 80));
      expect(controller.totalDuration, const Duration(seconds: 80));
    });

    test('shortening below zero while running completes the timer', () {
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));

      expect(controller.phase, RestTimerPhase.completed);
      expect(alerts.chimes, 1);
    });

    test('shortening below zero while paused stays paused at zero', () {
      controller.start(const Duration(seconds: 30));
      controller.pause();
      controller.adjust(const Duration(seconds: -60));

      expect(controller.phase, RestTimerPhase.paused);
      expect(controller.remaining, Duration.zero);
      expect(alerts.chimes, 0);

      controller.resume();
      expect(controller.phase, RestTimerPhase.completed,
          reason: 'there is nothing left to run');
      expect(alerts.chimes, 1);
    });
  });

  test('a restored profile brings its own last duration', () {
    controller.start(const Duration(seconds: 30));
    controller.stop();
    settings.stored = const Duration(minutes: 3);
    controller.forgetLastUsed();
    expect(controller.lastUsedDuration, const Duration(minutes: 3));
  });

  group('completion', () {
    test('announces exactly once', () {
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));

      expect(alerts.chimes, 1);
      expect(alerts.haptics, 1);
      expect(controller.isActive, isTrue,
          reason: 'completed must persist until acknowledged');
    });

    test('stays completed until acknowledged', () {
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));
      advance(const Duration(minutes: 10));

      expect(controller.phase, RestTimerPhase.completed);

      controller.acknowledgeCompletion();
      expect(controller.phase, RestTimerPhase.idle);
      expect(controller.isActive, isFalse);
    });

    test('acknowledgeCompletion is a no-op in every other phase', () {
      controller.acknowledgeCompletion();
      expect(controller.phase, RestTimerPhase.idle);

      controller.start(const Duration(seconds: 60));
      controller.acknowledgeCompletion();
      expect(controller.phase, RestTimerPhase.running);
    });

    test('a rest that ended while backgrounded completes silently on resume',
        () {
      controller.start(const Duration(seconds: 60));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      advance(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(controller.phase, RestTimerPhase.completed);
      // The scheduled notification already announced it; chiming here would
      // announce the same rest twice.
      expect(alerts.chimes, 0);
    });

    test('ended from the notification, it makes no sound', () {
      controller.start(const Duration(seconds: 60));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      controller.adjust(const Duration(seconds: -60));
      expect(controller.isCompleted, isTrue);
      expect((alerts.chimes, alerts.haptics), (0, 0));
    });

    test('a chime that cannot play is not an error of the app', () async {
      alerts.chimeFails = true;
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));
      await pumpEventQueue();
      expect(controller.isCompleted, isTrue);
    });

    test('with vibration off it chimes but does not buzz', () {
      settings.vibrationEnabled = false;
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));

      expect(alerts.haptics, 0);
      expect(alerts.chimes, 1);
    });

    test('with sound off a finished rest buzzes but does not chime', () {
      settings.soundEnabled = false;
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));

      expect(alerts.haptics, 1);
      expect(alerts.chimes, 0);
    });
  });

  group('a rest that ends on the ticker while backgrounded', () {
    // One real tick: the only way to reach the path Android takes when it
    // keeps the process running after the app is backgrounded.
    Future<void> finishOnTicker() async {
      controller.start(const Duration(seconds: 30));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      advance(const Duration(seconds: 31));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }

    test('leaves the alarm armed so its alert is not pulled', () async {
      await finishOnTicker();
      final armedFor = scheduler.scheduledFor;
      final cancels = scheduler.cancels;

      expect(controller.isCompleted, isTrue);
      expect(armedFor, isNotNull);
      expect(scheduler.ongoingRunning, isNull);

      // Whatever syncs next while still away must not take it down either.
      controller.didChangeAppLifecycleState(AppLifecycleState.hidden);
      expect(scheduler.cancels, cancels);
      expect(scheduler.scheduledFor, armedFor);
    });

    test('does not chime over the alert', () async {
      await finishOnTicker();

      expect(alerts.chimes, 0);
      expect(alerts.haptics, 0);
    });

    test('clears the delivered alert on returning to the app', () async {
      await finishOnTicker();
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(scheduler.scheduledFor, isNull);
      expect(controller.isCompleted, isTrue);
      expect(alerts.chimes, 0);
    });

    test('still chimes when the rest ends in the foreground', () async {
      controller.start(const Duration(seconds: 30));
      advance(const Duration(seconds: 31));
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(alerts.chimes, 1);
      expect(scheduler.scheduledFor, isNull);
    });

    test('a shade -15 s past zero still drops the now-pointless alarm', () {
      controller.start(const Duration(seconds: 30));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.scheduledFor, isNotNull);

      controller.adjust(const Duration(seconds: -60));

      expect(controller.isCompleted, isTrue);
      expect(scheduler.scheduledFor, isNull);
    });
  });

  group('stop', () {
    test('returns to idle from any phase', () {
      for (final reach in <void Function()>[
        () => controller.start(const Duration(seconds: 60)),
        () {
          controller.start(const Duration(seconds: 60));
          controller.pause();
        },
        () {
          controller.start(const Duration(seconds: 30));
          controller.adjust(const Duration(seconds: -60));
        },
      ]) {
        reach();
        controller.stop();
        expect(controller.phase, RestTimerPhase.idle);
        expect(controller.remaining, Duration.zero);
      }
    });

    // Roadmap N4: a process killed mid-rest leaves its alarm armed, and the
    // new process's controller starts idle. Finishing must still clear it.
    test('an idle stop still cancels the alarm and the ongoing notification',
        () async {
      controller.stop();
      await pumpEventQueue();
      expect(controller.phase, RestTimerPhase.idle);
      expect(scheduler.cancels, 1);
      expect(scheduler.ongoingHides, 1);
    });
  });

  group('startedSince', () {
    test('a rest belongs to the set logged before it, not to a later one', () {
      final first = clock;
      advance(const Duration(seconds: 5));
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 5));
      final second = clock;
      // Pausing, resuming and stretching it don't make it a new one.
      controller
        ..pause()
        ..resume()
        ..adjust(const Duration(seconds: 15));

      expect(controller.startedSince(first), isTrue);
      expect(controller.startedSince(second), isFalse);

      controller.start(const Duration(seconds: 90));
      expect(controller.startedSince(second), isTrue);
    });

    test('nor is there one before the first rest, or after stop', () {
      expect(controller.startedSince(clock), isFalse);
      controller.start(const Duration(seconds: 90));
      controller.stop();
      expect(controller.startedSince(clock), isFalse);
    });
  });

  group('leftovers from an earlier process', () {
    test('no rest: the alarm and the ongoing notification go', () async {
      await controller.clearLeftovers();
      expect(scheduler.cancels, 1);
      expect(scheduler.ongoingHides, 1);
    });

    test('never touches a rest this process is running', () async {
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      controller.start(const Duration(seconds: 60));
      await pumpEventQueue();
      final cancels = scheduler.cancels;
      await controller.clearLeftovers();
      expect(controller.phase, RestTimerPhase.running);
      expect(scheduler.cancels, cancels);
      expect(scheduler.scheduledFor, isNotNull);
    });
  });

  // Roadmap P4-M5. A second controller on the same store is the next process.
  group('after the process was killed', () {
    late RestTimerController next;
    late _FakeAlerts nextAlerts;

    setUp(() {
      nextAlerts = _FakeAlerts();
      next = RestTimerController(
        alerts: nextAlerts,
        settings: settings,
        scheduler: scheduler,
        store: store,
        now: () => clock,
      );
    });

    tearDown(() => next.dispose());

    test('a running rest goes on as if nothing had happened', () async {
      final setLogged = clock;
      controller.start(const Duration(seconds: 90));
      controller.adjust(const Duration(seconds: 15));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      advance(const Duration(seconds: 40));

      await next.restore();

      expect(next.isRunning, isTrue);
      expect(next.remaining, const Duration(seconds: 65));
      expect(next.totalDuration, const Duration(seconds: 105));
      expect(next.startedSince(setLogged), isTrue);
      expect(next.startedSince(clock), isFalse);
      // On screen now: the chime announces it, not the old alarm.
      expect(scheduler.scheduledFor, isNull);
      expect(scheduler.ongoingRunning, isNull);
    });

    test('it ends with the chime, and can be killed again', () async {
      controller.start(const Duration(seconds: 30));
      advance(const Duration(seconds: 29));
      await next.restore();
      advance(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(next.isCompleted, isTrue);
      expect(nextAlerts.chimes, 1);
      expect((await store.read())!.phase, RestTimerPhase.completed);
    });

    test('one that ended meanwhile says so, without a sound', () async {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(minutes: 5));

      await next.restore();

      expect(next.isCompleted, isTrue);
      expect(next.progress, 1);
      expect(nextAlerts.chimes + nextAlerts.haptics, 0);
    });

    test('a paused rest is still paused, with the same time left', () async {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 20));
      controller.pause();
      advance(const Duration(minutes: 10));

      await next.restore();

      expect(next.isPaused, isTrue);
      expect(next.remaining, const Duration(seconds: 70));
      next.resume();
      advance(const Duration(seconds: 10));
      expect(next.remaining, const Duration(seconds: 60));
    });

    test('"Rest done" stays until it is acknowledged, then never again',
        () async {
      controller.start(const Duration(seconds: 30));
      controller.adjust(const Duration(seconds: -60));
      await next.restore();
      expect(next.isCompleted, isTrue);

      next.acknowledgeCompletion();
      expect(store.disk, isNull);
    });

    test('a stopped rest does not come back', () async {
      controller.start(const Duration(seconds: 90));
      controller.stop();
      await next.restore();
      expect(next.phase, RestTimerPhase.idle);
    });

    test('stop forgets a saved rest even before it was restored', () {
      controller.start(const Duration(seconds: 90));
      next.stop();
      expect(store.disk, isNull);
    });

    test('a rest already begun here wins over the saved one', () async {
      controller.start(const Duration(seconds: 90));
      next.start(const Duration(seconds: 30));
      store.disk = jsonEncode(SavedRest(
        phase: RestTimerPhase.paused,
        startedAt: clock,
        total: const Duration(seconds: 90),
        pausedRemaining: const Duration(seconds: 90),
      ).toJson());
      await next.restore();
      expect(next.isRunning, isTrue);
      expect(next.remaining, const Duration(seconds: 30));
    });

    test("the phone's clock set back meanwhile doesn't hold it up", () async {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(hours: -1));
      await next.restore();
      expect(next.remaining, const Duration(seconds: 90));
      advance(const Duration(seconds: 30));
      expect(next.remaining, const Duration(seconds: 60));
    });

    test('left again before it ends, it arms the alarm', () async {
      controller.start(const Duration(seconds: 90));
      advance(const Duration(seconds: 30));
      await next.restore();
      next.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.scheduledFor, clock.add(const Duration(seconds: 60)));
      expect(scheduler.ongoingRunning, isTrue);
    });

    test('the countdown itself writes nothing', () async {
      controller.start(const Duration(seconds: 90));
      final writes = store.writes;
      advance(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(store.writes, writes);
    });
  });

  group('notification scheduling', () {
    test('nothing is armed while the app is foregrounded', () {
      controller.start(const Duration(seconds: 90));

      expect(scheduler.scheduledFor, isNull);
    });

    test('schedules on backgrounding and cancels on resume', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);

      expect(scheduler.scheduledFor, clock.add(const Duration(seconds: 90)));

      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(scheduler.scheduledFor, isNull);
    });

    test('inactive is ignored, so a glance does not churn the alarm', () {
      controller.start(const Duration(seconds: 90));
      final schedulesBefore = scheduler.schedules;
      final cancelsBefore = scheduler.cancels;

      controller.didChangeAppLifecycleState(AppLifecycleState.inactive);

      expect(scheduler.schedules, schedulesBefore);
      expect(scheduler.cancels, cancelsBefore);
    });

    test('stopping while backgrounded cancels the pending notification', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.scheduledFor, isNotNull);

      controller.stop();
      expect(scheduler.scheduledFor, isNull);
    });

    test('a paused timer arms nothing, since it has no end time', () {
      controller.start(const Duration(seconds: 90));
      controller.pause();
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);

      expect(scheduler.scheduledFor, isNull);
    });

    test('a shade adjustment while backgrounded re-arms the alarm', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.scheduledFor, clock.add(const Duration(seconds: 90)));

      controller.adjust(const Duration(seconds: 15));

      expect(scheduler.scheduledFor, clock.add(const Duration(seconds: 105)));
    });
  });

  group('ongoing notification', () {
    test('is not posted for a foregrounded rest, matching the alarm', () {
      controller.start(const Duration(seconds: 90));

      expect(scheduler.ongoingRunning, isNull);
      expect(scheduler.scheduledFor, isNull);
    });

    test('appears on backgrounding and disappears on resume', () {
      controller.start(const Duration(seconds: 90));

      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(scheduler.ongoingRunning, isTrue);

      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(scheduler.ongoingRunning, isNull);
    });

    test('reports the paused phase with the remaining time while backgrounded', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      advance(const Duration(seconds: 20));
      controller.pause();

      expect(scheduler.ongoingRunning, isFalse);
      expect(scheduler.ongoingRemaining, const Duration(seconds: 70));
    });

    test('comes back on resume while still backgrounded', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      controller.pause();
      controller.resume();

      expect(scheduler.ongoingRunning, isTrue);
    });

    test('is taken down by stopping', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      final hidesBefore = scheduler.ongoingHides;

      controller.stop();

      expect(scheduler.ongoingHides, hidesBefore + 1);
      expect(scheduler.ongoingRunning, isNull);
    });

    test('is taken down on completion, leaving the alert to announce it', () {
      controller.start(const Duration(seconds: 90));
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      advance(const Duration(seconds: 90));
      controller.adjust(const Duration(seconds: -15));

      expect(controller.isCompleted, isTrue);
      expect(scheduler.ongoingRunning, isNull);
    });

    test('is not posted before a timer ever runs', () {
      expect(scheduler.ongoingShows, 0);
    });
  });

  group('last used duration', () {
    test('falls back to the persisted value before any timer runs', () {
      settings.stored = const Duration(minutes: 2);
      expect(controller.lastUsedDuration, const Duration(minutes: 2));
    });

    test('starting a timer persists the duration', () {
      controller.start(const Duration(minutes: 3));

      expect(settings.stored, const Duration(minutes: 3));
      expect(controller.lastUsedDuration, const Duration(minutes: 3));
    });

    test('persists the clamped value, not the raw request', () {
      controller.start(const Duration(hours: 1));
      expect(settings.stored, RestTimerController.maxDuration);
    });

    test('a rest that is not remembered (the coach\'s) leaves it alone', () {
      settings.stored = const Duration(minutes: 2);
      controller.start(const Duration(seconds: 150), remember: false);

      expect(controller.isRunning, isTrue);
      expect(controller.totalDuration, const Duration(seconds: 150));
      expect(settings.writes, 0);
      expect(controller.lastUsedDuration, const Duration(minutes: 2));
    });
  });
}
