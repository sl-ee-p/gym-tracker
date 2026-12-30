/// How steadily a habit is kept, and what to aim at. Pure Dart; the reasons
/// are in `docs/BODY.md` § 6.
///
/// There is no streak on purpose: a day missed costs that day, never what
/// came before it.
library;

import 'dart:math' as math;

import 'body_shape.dart';

/// The days [isDone] says yes to, from [monday] to [today] (days since the
/// epoch), both included.
int doneThisWeek(
  bool Function(int day) isDone, {
  required int monday,
  required int today,
}) {
  var count = 0;
  for (var day = monday; day <= today; day++) {
    if (isDone(day)) count++;
  }
  return count;
}

/// The days done out of the last thirty, or out of those since the habit was
/// first logged ([since]) when that is less. Today is left out until it is
/// done: the day isn't over.
({int done, int days}) recentDays(
  bool Function(int day) isDone, {
  required int today,
  required int? since,
  int days = 30,
}) {
  if (since == null || since > today) return (done: 0, days: 0);
  final last = isDone(today) ? today : today - 1;
  final first = math.max(since, last - days + 1);
  var count = 0;
  for (var day = first; day <= last; day++) {
    if (isDone(day)) count++;
  }
  return (done: count, days: math.max(0, last - first + 1));
}

/// Ml of drinks a day to start from: 28 for each kg, which is the 35 of all
/// water less the fifth that comes with food, between 1.6 and 4 litres.
/// Without a weight, EFSA's own figures for adults less that fifth.
int suggestedWaterMl({BodySex? sex, double? weightKg}) {
  final ml = weightKg != null
      ? 28 * weightKg
      : sex == BodySex.female
      ? 1600.0
      : 2000.0;
  return (ml.clamp(1600, 4000) / 100).round() * 100;
}

/// Steps a day to start from: where the benefit levels off, 8,000 to 10,000
/// under sixty and 6,000 to 8,000 from then on.
int suggestedSteps(int? age) => age != null && age >= 60 ? 7000 : 8000;
