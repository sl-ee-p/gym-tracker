// Run by test/coach/calendar_days_dst_test.dart with TZ set: prints the
// coach's day counts across both European clock changes of 2026.
import 'package:gym_app/coach/today_plan.dart';

void main() {
  print(
    calendarDaysBetween(DateTime(2026, 3, 25, 18), DateTime(2026, 4, 1, 18)),
  );
  print(
    calendarDaysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 29, 1)),
  );
  print(
    calendarDaysBetween(DateTime(2026, 10, 21, 18), DateTime(2026, 10, 28, 18)),
  );
}
