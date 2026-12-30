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

  List<String> methods() => [for (final c in calls) c.method];

  test('a rest skipped while its alarm is being set never rings', () async {
    gate = Completer();
    final scheduling = service
        .scheduleRestComplete(DateTime.now().add(const Duration(minutes: 2)));
    await service.cancelRestComplete();
    gate!.complete();
    await scheduling;

    expect(methods(), isNot(contains('zonedSchedule')));
  });

  test('of two overlapping alarms only the later one is set', () async {
    gate = Completer();
    final now = DateTime.now();
    final first = service.scheduleRestComplete(now.add(const Duration(minutes: 1)));
    final second =
        service.scheduleRestComplete(now.add(const Duration(minutes: 5)));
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
    );
    final shown = calls.singleWhere((c) => c.method == 'show').arguments as Map;
    expect(shown['body'], contains('1:02'));
  });

  test('a rest that is over takes its ongoing notification down', () async {
    await service.showRestOngoing(
        running: true, endTime: DateTime.now(), remaining: Duration.zero);

    expect(methods(), ['cancel']);
  });
}
