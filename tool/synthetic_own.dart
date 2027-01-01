// The coach guard's made-up lifter with rep ranges of their own (plan 13,
// G1): the varied history of synthetic_varied.dart, with a range on some of
// its lifts. No personal data; written by
// `dart run tool/make_synthetic_history.dart --own`.
//
// What was lifted stays as it was, so a range is often above or below it:
// that is what a lifter's history looks like on the day they set one.
import 'synthetic_varied.dart';

/// By exercise name; a side for a lift whose reps count both.
const ownRanges = {
  // Under, around and above what this lifter does.
  'Bench Press': (lo: 3, hi: 5),
  'Squat': (lo: 6, hi: 9),
  'Lat Pulldown': (lo: 12, hi: 15),
  // One number.
  'Romanian Deadlift': (lo: 8, hi: 8),
  // A step is over 12.5% of the weight.
  'Barbell Curl': (lo: 10, hi: 12),
  // Body weight, added load, assistance and both sides.
  'Push-ups': (lo: 8, hi: 12),
  'Pull-ups': (lo: 4, hi: 6),
  'Assisted Pull-up': (lo: 8, hi: 10),
  'Single-arm Row': (lo: 8, hi: 10),
};

Map<String, Object?> syntheticOwnBackup() {
  final backup = variedSyntheticBackup();
  final tables = backup['tables']! as Map<String, Object?>;
  for (final e in tables['exercises']! as List<Map<String, Object?>>) {
    final own = ownRanges[e['name']];
    if (own == null) continue;
    e['repMin'] = own.lo;
    e['repMax'] = own.hi;
  }
  return backup;
}
