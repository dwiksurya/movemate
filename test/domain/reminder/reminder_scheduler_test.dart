import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:movemate/domain/reminder/reminder_scheduler.dart';

void main() {
  late tz.Location utc;

  setUpAll(() {
    utc = tz.UTC;
  });

  tz.TZDateTime at(int year, int month, int day, [int h = 0, int m = 0]) =>
      tz.TZDateTime(utc, year, month, day, h, m);

  group('buildReminders', () {
    test('fires offset before planned time on the scheduled weekday', () {
      // 2026-08-30 is a Sunday; Mon 8/31 18:00 workout, 30 min offset
      // → reminder Mon 8/31 17:30.
      final now = at(2026, 8, 30, 12);
      final reminders = buildReminders(
        slots: const [ReminderSlot(weekday: 1, workoutName: 'Full Body A')],
        plan: const ReminderPlan(workoutTimeMinutes: 18 * 60, offsetMinutes: 30),
        location: utc,
        now: now,
      );

      expect(reminders, hasLength(1));
      expect(reminders.single.id, 1);
      expect(reminders.single.title, 'Workout Reminder');
      expect(reminders.single.body, 'Full Body A\nStarts in 30 minutes.');
      expect(reminders.single.firstFireAt, at(2026, 8, 31, 17, 30));
    });

    test('skips to next week when today\'s occurrence already passed', () {
      // Wednesday 9/2 workout; now is Wednesday 20:00 → fire Wed 9/9.
      final now = at(2026, 9, 2, 20);
      final reminders = buildReminders(
        slots: const [ReminderSlot(weekday: 3, workoutName: 'Full Body B')],
        plan: const ReminderPlan(workoutTimeMinutes: 18 * 60, offsetMinutes: 30),
        location: utc,
        now: now,
      );

      expect(reminders.single.firstFireAt, at(2026, 9, 9, 17, 30));
    });

    test('schedules later this week for a future weekday', () {
      // Friday 9/4 workout; now is Sunday 8/30 → fire Fri 9/4.
      final now = at(2026, 8, 30, 12);
      final reminders = buildReminders(
        slots: const [ReminderSlot(weekday: 5, workoutName: 'Full Body C')],
        plan: const ReminderPlan(workoutTimeMinutes: 7 * 60, offsetMinutes: 30),
        location: utc,
        now: now,
      );

      expect(reminders.single.firstFireAt, at(2026, 9, 4, 6, 30));
    });

    test('negative fire time rolls to the previous day', () {
      // Planned 00:15 with 30 min offset → 23:45 the day before.
      final now = at(2026, 8, 30, 12);
      final reminders = buildReminders(
        slots: const [ReminderSlot(weekday: 1, workoutName: 'Full Body A')],
        plan: const ReminderPlan(workoutTimeMinutes: 15, offsetMinutes: 30),
        location: utc,
        now: now,
      );

      // Mon 8/31 workout → reminder Sun 8/30 23:45 (still after `now`).
      expect(reminders.single.firstFireAt, at(2026, 8, 30, 23, 45));
    });

    test('same weekday slots collapse into one reminder', () {
      final now = at(2026, 8, 30, 12);
      final reminders = buildReminders(
        slots: const [
          ReminderSlot(weekday: 1, workoutName: 'Full Body A'),
          ReminderSlot(weekday: 1, workoutName: 'Full Body B'),
        ],
        plan: const ReminderPlan(workoutTimeMinutes: 18 * 60, offsetMinutes: 30),
        location: utc,
        now: now,
      );

      expect(reminders, hasLength(1));
      expect(reminders.single.id, 1);
      expect(reminders.single.body, 'Full Body A & Full Body B\nStarts in 30 minutes.');
    });

    test('empty schedule yields no reminders', () {
      final reminders = buildReminders(
        slots: const [],
        plan: const ReminderPlan(workoutTimeMinutes: 18 * 60, offsetMinutes: 30),
        location: utc,
        now: at(2026, 8, 30, 12),
      );

      expect(reminders, isEmpty);
    });

    test('zero offset reads "Starts now."', () {
      final reminders = buildReminders(
        slots: const [ReminderSlot(weekday: 2, workoutName: 'Push')],
        plan: const ReminderPlan(workoutTimeMinutes: 18 * 60, offsetMinutes: 0),
        location: utc,
        now: at(2026, 8, 30, 12),
      );

      expect(reminders.single.body, 'Push\nStarts now.');
    });
  });
}
