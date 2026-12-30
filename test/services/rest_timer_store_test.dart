// The rest kept for the next process (roadmap P4-M5): whose it is, and that
// nothing on disk can keep the app from starting.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/models/workout_session.dart';
import 'package:gym_app/providers/rest_timer_controller.dart';
import 'package:gym_app/services/rest_timer_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final date = DateTime(2026, 12, 30, 18, 4, 5, 6, 7);
  final rest = SavedRest(
    phase: RestTimerPhase.running,
    startedAt: DateTime(2026, 12, 30, 18, 30, 1, 2, 3),
    total: const Duration(seconds: 90),
    endTime: DateTime(2026, 12, 30, 18, 31, 31, 2, 3),
  );

  WorkoutSession? workout;
  final store = PrefsRestTimerStore(() => workout);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    workout = WorkoutSession(id: 7, date: date);
  });

  test('gives back the rest of the workout still open', () async {
    await store.write(rest);
    // As read from the database by the next process.
    workout = WorkoutSession.fromMap(workout!.toMap());
    final saved = (await store.read())!;
    expect(saved.toJson(), rest.toJson());
    expect(saved.startedAt, rest.startedAt);
    expect(saved.endTime, rest.endTime);
  });

  test('not once that workout is over, or for another one', () async {
    await store.write(rest);
    workout = null;
    expect(await store.read(), isNull);
    workout = WorkoutSession(id: 8, date: date);
    expect(await store.read(), isNull);
    // A restored backup may use the same id again.
    workout = WorkoutSession(id: 7, date: DateTime(2025, 3, 1));
    expect(await store.read(), isNull);
  });

  test('nothing is kept without a workout, or after null', () async {
    final prefs = await SharedPreferences.getInstance();
    await store.write(rest);
    expect(prefs.containsKey(PrefsRestTimerStore.prefsKey), isTrue);
    await store.write(null);
    expect(prefs.containsKey(PrefsRestTimerStore.prefsKey), isFalse);

    await store.write(rest);
    workout = null;
    await store.write(rest);
    expect(prefs.containsKey(PrefsRestTimerStore.prefsKey), isFalse);
  });

  test('the last of several quick changes is the one kept', () async {
    // Startup has read it before any rest can change.
    await store.read();
    final paused = SavedRest(
      phase: RestTimerPhase.paused,
      startedAt: rest.startedAt,
      total: rest.total,
      pausedRemaining: const Duration(seconds: 40),
    );
    await Future.wait([
      store.write(null),
      store.write(rest),
      store.write(paused),
    ]);
    expect((await store.read())!.phase, RestTimerPhase.paused);
  });

  test('damaged text is no rest, not a crash', () async {
    for (final text in ['', '{', '[]', '{"workoutId":7}']) {
      SharedPreferences.setMockInitialValues({
        PrefsRestTimerStore.prefsKey: text,
      });
      expect(await store.read(), isNull, reason: text);
    }
    final whole =
        '{"workoutId":7,"workoutDate":"${date.toIso8601String()}",'
        '"rest":{"phase":"unheard of","startedAt":1}}';
    SharedPreferences.setMockInitialValues({
      PrefsRestTimerStore.prefsKey: whole,
    });
    expect(await store.read(), isNull);
  });
}
