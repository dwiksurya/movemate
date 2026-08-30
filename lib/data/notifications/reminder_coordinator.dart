import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/reminder/reminder_scheduler.dart';
import '../repositories/providers.dart';
import '../repositories/settings_repository.dart';
import '../repositories/workout_repository.dart';
import 'notification_service.dart';

/// User-facing reminder preferences parsed from `app_settings` (PRD §36).
class ReminderConfig {
  final bool enabled;
  final int offsetMinutes;

  /// Planned workout start, minutes since midnight.
  final int workoutTimeMinutes;

  const ReminderConfig({
    required this.enabled,
    required this.offsetMinutes,
    required this.workoutTimeMinutes,
  });

  static const defaults = ReminderConfig(
    enabled: false,
    offsetMinutes: 30,
    workoutTimeMinutes: 18 * 60,
  );

  static ReminderConfig parse(Map<String, String> map) {
    return ReminderConfig(
      enabled: map[SettingsRepository.reminderEnabledKey] == '1',
      offsetMinutes:
          int.tryParse(map[SettingsRepository.reminderOffsetMinKey] ?? '') ??
              defaults.offsetMinutes,
      workoutTimeMinutes:
          int.tryParse(map[SettingsRepository.workoutTimeMinKey] ?? '') ??
              defaults.workoutTimeMinutes,
    );
  }
}

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

final reminderConfigProvider = StreamProvider<ReminderConfig>((ref) {
  return ref.watch(settingsRepositoryProvider).watchAll().map(ReminderConfig.parse);
});

/// Keep-alive view of the weekly grid; the coordinator keeps it subscribed so
/// reminder re-scheduling happens even with no screen watching the schedule.
final _scheduleProvider = StreamProvider<List<ScheduleEntry>>((ref) {
  return ref.watch(workoutRepositoryProvider).watchSchedule();
});

/// Keeps scheduled system notifications in sync with the weekly schedule and
/// reminder settings (PLAN §5 M5: "reschedule otomatis saat schedule berubah").
/// Rebuilds — and re-applies — whenever either side changes. Enable by
/// watching it once from the app root.
final reminderSyncProvider = StreamProvider<void>((ref) async* {
  final schedule = await ref.watch(_scheduleProvider.future);
  final config = await ref.watch(reminderConfigProvider.future);
  final service = ref.watch(notificationServiceProvider);

  if (!config.enabled || !(await service.areNotificationsEnabled())) {
    await service.cancelAllReminders();
    return;
  }

  final reminders = buildReminders(
    slots: [
      for (final entry in schedule)
        ReminderSlot(weekday: entry.weekday, workoutName: entry.workoutName),
    ],
    plan: ReminderPlan(
      workoutTimeMinutes: config.workoutTimeMinutes,
      offsetMinutes: config.offsetMinutes,
    ),
    location: tz.local,
    now: tz.TZDateTime.now(tz.local),
  );
  await service.applyReminders(reminders);
});
