/// Local-calendar helpers for history & progress (PLAN §5 M4 DoD: pakai
/// tanggal lokal, bukan UTC).
library;

const _monthAbbrevs = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Local midnight of the Monday starting the week that contains [now].
DateTime localWeekStart(DateTime now) =>
    DateTime(now.year, now.month, now.day - (now.weekday - 1));

/// Local midnight of the first day of [now]'s month.
DateTime localMonthStart(DateTime now) => DateTime(now.year, now.month, 1);

/// Same local calendar day (ignoring time)?
bool isSameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Short label for a history entry's day: 'Today', 'Yesterday', or 'Aug 19'.
String historyDateLabel(DateTime when, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final day = DateTime(when.year, when.month, when.day);
  final todayDay = DateTime(today.year, today.month, today.day);
  final diff = todayDay.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return '${_monthAbbrevs[when.month - 1]} ${when.day}';
}

/// 'Aug 19, 2026' — used on the session detail header.
String fullDateLabel(DateTime when) =>
    '${_monthAbbrevs[when.month - 1]} ${when.day}, ${when.year}';
