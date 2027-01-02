// The rest timer does not wait for one notification call before making the
// next. These hold the service to the last request winning, against the real
// plugin over a mocked platform channel.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/notification_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
  const timezone = MethodChannel('flutter_timezone');
  final service = NotificationService.instance;
  final calls = <MethodCall>[];

  /// Holds the exact-alarm question until completed, when set.
  Completer<void>? gate;

  setUpAll(() async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(timezone, (_) async => 'Europe/Rome')
      ..setMockMethodCallHandler(plugin, (call) async {
        calls.add(call);
        if (call.method == 'canScheduleExactNotifications') {
          await gate?.future;
          return true;
        }
        return call.method == 'initialize' ? true : null;
      });
    await service.initialize();
  });

  setUp(() {
    calls.clear();
    gate = null;
  });

  Future<void> ring(DateTime at, {bool sound = true, bool vibration = true}) =>
      service.scheduleRestComplete(at, sound: sound, vibration: vibration);

  List<String> methods() => [for (final c in calls) c.method];

  test('a rest skipped while its alarm is being set never rings', () async {
    gate = Completer();
    final scheduling = ring(DateTime.now().add(const Duration(minutes: 2)));
    await service.cancelRestComplete();
    gate!.complete();
    await scheduling;

    expect(methods(), isNot(contains('zonedSchedule')));
  });

  test('of two overlapping alarms only the later one is set', () async {
    gate = Completer();
    final now = DateTime.now();
    final first = ring(now.add(const Duration(minutes: 1)));
    final second =
        ring(now.add(const Duration(minutes: 5)));
    gate!.complete();
    await Future.wait([first, second]);

    expect(methods().where((m) => m == 'zonedSchedule'), hasLength(1));
  });

  test('a first rest asks to post notifications and opens no settings page',
      () async {
    await service.ensurePermissions();
    expect(methods(), contains('requestNotificationsPermission'));
    expect(methods(), isNot(contains('requestExactAlarmsPermission')));

    // That page is the button's in the rest timer's sheet.
    await service.openExactAlarmSettings();
    expect(methods(), contains('requestExactAlarmsPermission'));
  });

  test('a paused rest shows the seconds the app shows', () async {
    await service.showRestOngoing(
      running: false,
      endTime: null,
      remaining: const Duration(seconds: 61, milliseconds: 400),
      step: 15,
    );
    final shown = calls.singleWhere((c) => c.method == 'show').arguments as Map;
    expect(shown['body'], contains('1:02'));
  });

  test('a rest that is over takes its ongoing notification down', () async {
    await service.showRestOngoing(
        running: true, endTime: DateTime.now(), remaining: Duration.zero, step: 15);

    expect(methods(), ['cancel']);
  });

  test('the end of a rest sounds and vibrates as asked (plan 14, M3)', () async {
    // A channel's sound and vibration are fixed: each pair needs its own, and
    // the first two are on phones out there.
    for (final (sound, vibration, channel) in [
      (true, true, 'rest_timer'),
      (false, true, 'rest_timer_silent'),
      (true, false, 'rest_timer_no_vibration'),
      (false, false, 'rest_timer_quiet'),
    ]) {
      calls.clear();
      await ring(
        DateTime.now().add(const Duration(minutes: 2)),
        sound: sound,
        vibration: vibration,
      );
      final set = calls.singleWhere((c) => c.method == 'zonedSchedule');
      final android =
          (set.arguments as Map)['platformSpecifics'] as Map<Object?, Object?>;
      expect(android['channelId'], channel);
      expect(android['playSound'], sound, reason: channel);
      expect(android['enableVibration'], vibration, reason: channel);
      expect(android['sound'], sound ? 'timer_complete' : isNull);
    }
  });

  test('the buttons say how much, their ids do not', () async {
    await service.showRestOngoing(
      running: true,
      endTime: DateTime.now().add(const Duration(minutes: 1)),
      remaining: const Duration(minutes: 1),
      step: 5,
    );
    final shown = calls.singleWhere((c) => c.method == 'show').arguments as Map;
    final actions = (shown['platformSpecifics'] as Map)['actions'] as List;
    expect(
      [for (final Map action in actions) (action['id'], action['title'])],
      [
        ('rest_less', '-5s'),
        ('rest_pause', anything),
        ('rest_more', '+5s'),
      ].map((a) => isA<(Object?, Object?)>()
          .having((x) => x.$1, 'id', a.$1)
          .having((x) => x.$2, 'title', a.$2)),
    );
  });
}
