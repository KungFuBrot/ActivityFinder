/// Days as text: "2026-12-27", with a time "2026-12-27T15:00". That is how the data
/// has them, and they can be compared and sorted as they are.
library;

String _two(int n) => n.toString().padLeft(2, '0');

String dayOf(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String stampOf(DateTime d) => '${dayOf(d)}T${_two(d.hour)}:${_two(d.minute)}';

String plusDays(String day, int days) {
  final d = DateTime.parse(day.substring(0, 10));
  return dayOf(DateTime(d.year, d.month, d.day + days)); // counts days, not hours: safe when the clocks change
}

/// The periods to choose from.
enum When { today, tomorrow, weekend, week, all }

/// First and last day of a period.
(String, String) periodOf(When when, DateTime now) {
  final today = dayOf(now);
  return switch (when) {
    When.today => (today, today),
    When.tomorrow => (plusDays(today, 1), plusDays(today, 1)),
    // On Saturday and Sunday it is the weekend that is already on.
    When.weekend => (now.weekday >= 6 ? today : plusDays(today, 6 - now.weekday), plusDays(today, 7 - now.weekday)),
    When.week => (today, plusDays(today, 6)),
    When.all => (today, '9999-12-31'),
  };
}
