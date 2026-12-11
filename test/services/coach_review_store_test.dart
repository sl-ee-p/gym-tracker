// Dismissed weekly-review suggestions: remembered for their week only, and
// other weeks' entries are dropped on the next write.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/services/coach_review_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final week = DateTime(2026, 12, 7);
  final lastWeek = DateTime(2026, 11, 30);

  test('remembers a dismissal for its week only', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CoachReviewStore();
    await store.dismiss(lastWeek, 'sessions');
    await store.dismiss(week, 'volume:Chest');
    await store.dismiss(week, 'volume:Chest');

    expect(await store.dismissed(week), {'volume:Chest'});
    expect(await store.dismissed(lastWeek), isEmpty); // pruned
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(CoachReviewStore.prefsKey), [
      '2026-12-07|volume:Chest',
    ]);
  });
}
