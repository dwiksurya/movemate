/// Pure reminder math (PRD §36, PLAN §5 M5): turns weekly schedule slots into
/// notification payloads. No Flutter/IO so it stays unit-testable — the
/// platform wrapper in `data/notifications` only applies the result.
library;

import 'package:timezone/timezone.dart' as tz;

/// One scheduled workout day: 1 = Monday .. 7 = Sunday (DateTime.weekday).
class ReminderSlot {
  final int weekday;
  final String workoutName;

  const ReminderSlot({required this.weekday, required this.workoutName});
}

/// A notification to be posted by the platform layer.
class ScheduledReminder {
  /// Stable per weekday (1..7) so re-scheduling replaces, never duplicates.
  final int id;
  final String title;
  final String body;

  /// First occurrence; the platform layer repeats it weekly afterwards.
  final tz.TZDateTime firstFireAt;

  const ScheduledReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.firstFireAt,
  });
}

class ReminderPlan {
  /// Minutes since midnight the user plans to start the workout.
  final int workoutTimeMinutes;

  /// How long before [workoutTimeMinutes] the reminder fires (PRD §36).
  final int offsetMinutes;

  const ReminderPlan({
    required this.workoutTimeMinutes,
    required this.offsetMinutes,
  });
}

/// Computes one weekly reminder per slot, firing [ReminderPlan.offsetMinutes]
/// before the planned workout time. Slots on the same weekday collapse into a
/// single reminder naming every workout that day.
List<ScheduledReminder> buildReminders({
  required List<ReminderSlot> slots,
  required ReminderPlan plan,
  required tz.Location location,
  required tz.TZDateTime now,
}) {
  if (slots.isEmpty) return const [];

  // Group workouts by weekday so a slot day with 2 workouts gets 1 reminder.
  final namesByWeekday = <int, List<String>>{};
  for (final slot in slots) {
    namesByWeekday.putIfAbsent(slot.weekday, () => []).add(slot.workoutName);
  }

  var fireMinutes = plan.workoutTimeMinutes - plan.offsetMinutes;
  var dayShift = 0;
  while (fireMinutes < 0) {
    fireMinutes += 24 * 60;
    dayShift -= 1;
  }
  final fireHour = fireMinutes ~/ 60;
  final fireMinute = fireMinutes % 60;

  final reminders = <ScheduledReminder>[];
  for (final entry in namesByWeekday.entries) {
    var fireAt = _nextWeekdayAt(
      now: now,
      weekday: entry.key,
      hour: fireHour,
      minute: fireMinute,
      dayShift: dayShift,
    );
    if (!fireAt.isAfter(now)) {
      // Occurrence already passed (or equal) — schedule next week's.
      fireAt = fireAt.add(const Duration(days: 7));
    }
    reminders.add(ScheduledReminder(
      id: entry.key,
      title: 'Workout Reminder',
      body: _body(entry.value, plan.offsetMinutes),
      firstFireAt: fireAt,
    ));
  }
  reminders.sort((a, b) => a.firstFireAt.compareTo(b.firstFireAt));
  return reminders;
}

String _body(List<String> workouts, int offsetMinutes) {
  final names = workouts.toSet().toList();
  final workoutPart =
      names.length == 1 ? names.first : '${names.take(names.length - 1).join(', ')} & ${names.last}';
  final when = switch (offsetMinutes) {
    <= 0 => 'Starts now.',
    15 => 'Starts in 15 minutes.',
    30 => 'Starts in 30 minutes.',
    60 => 'Starts in 1 hour.',
    _ => 'Starts in $offsetMinutes minutes.',
  };
  return '$workoutPart\n$when';
}

tz.TZDateTime _nextWeekdayAt({
  required tz.TZDateTime now,
  required int weekday,
  required int hour,
  required int minute,
  required int dayShift,
}) {
  // Days from `now` (midnight) to the most recent occurrence of `weekday`.
  var daysAhead = (weekday - now.weekday) % 7;
  var date = tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day + daysAhead + dayShift,
    hour,
    minute,
  );
  return date;
}
