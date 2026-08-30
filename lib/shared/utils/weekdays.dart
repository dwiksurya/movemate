/// Weekday helpers; index 0 = Monday .. 6 = Sunday (matches
/// `DateTime.weekday - 1` and the `schedule_slots.weekday` convention).
const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const weekdayAbbrevs = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

extension WeekdayLabel on int {
  String get weekdayName => weekdayNames[this - 1];
  String get weekdayAbbrev => weekdayAbbrevs[this - 1];
}
