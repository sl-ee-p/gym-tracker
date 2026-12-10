import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/coach/coach_models.dart';
import 'package:gym_app/coach/rest.dart';

bool _compound(String name, [List<String> groups = const []]) =>
    isCompoundLift(name: name, muscleGroups: groups, plateLoaded: false);

void main() {
  group('isCompoundLift', () {
    test('two groups including a big one', () {
      expect(_compound('Incline Chest Press', ['Chest', 'Shoulders']), isTrue);
      expect(_compound('Lat Machine', ['Lats', 'Biceps']), isTrue);
      expect(_compound('Leg Press', ['Quadriceps', 'Glutes']), isTrue);
    });

    test('minor groups never make a lift compound', () {
      expect(_compound('Hammer Curls', ['Biceps', 'Forearms']), isFalse);
      expect(_compound('Lumbar', ['Back', 'Lower Back']), isFalse);
      expect(_compound('Face Pulls', ['Rear Delts', 'Back']), isFalse);
    });

    test('the name decides for single-group lifts', () {
      expect(_compound('Chest Press', ['Chest']), isTrue);
      expect(_compound('Shoulder Press', ['Shoulders']), isTrue);
      expect(_compound('Low Row', ['Back']), isTrue);
      expect(_compound('Pull-ups'), isTrue);
      expect(_compound('Panca piana'), isTrue);
      expect(_compound('Triceps Pressdown', ['Triceps']), isFalse);
      expect(_compound('Delts Machine', ['Shoulders']), isFalse);
      expect(_compound('Preacher Curl (machine)'), isFalse);
    });

    test('plate-loaded lifts are compound', () {
      expect(
        isCompoundLift(name: 'Curl', muscleGroups: [], plateLoaded: true),
        isTrue,
      );
    });
  });

  test('suggestedRestSeconds: longer for compound lifts and hard sets', () {
    for (final compound in [false, true]) {
      final short = suggestedRestSeconds(NextSetRest.short, compound: compound);
      final normal = suggestedRestSeconds(
        NextSetRest.normal,
        compound: compound,
      );
      final long = suggestedRestSeconds(NextSetRest.long, compound: compound);
      expect(short, lessThan(normal));
      expect(normal, lessThan(long));
    }
    expect(suggestedRestSeconds(NextSetRest.normal, compound: false), 90);
    expect(suggestedRestSeconds(NextSetRest.normal, compound: true), 150);
  });
}
