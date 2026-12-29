import '../body/weight_trend.dart';
import '../models/weight_entry.dart';
import 'app_date.dart';

/// One weight a day, the last of each, oldest first: what the trend is worked
/// out from.
List<DayWeight> dailyWeights(Iterable<WeightEntry> entries) {
  final days = <int, WeightEntry>{};
  for (final entry in entries) {
    final day = epochDay(entry.date);
    final other = days[day];
    if (other == null || !entry.date.isBefore(other.date)) days[day] = entry;
  }
  return [
    for (final day in days.keys.toList()..sort())
      (day: day, kg: days[day]!.weight),
  ];
}
