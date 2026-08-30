import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/reminder/reminder_scheduler.dart';

/// Platform wrapper around flutter_local_notifications: init, permission,
/// and applying the weekly reminder plan produced by
/// `domain/reminder/reminder_scheduler.dart` (PRD §36).
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channel = AndroidNotificationDetails(
    'workout_reminders',
    'Workout reminders',
    channelDescription: 'Reminders for scheduled workouts',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// Resolves the device time zone once at startup so reminder math and
  /// `tz.local` reads are correct everywhere.
  static Future<void> initTimezone() async {
    initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (_) {
      // Keep UTC fallback — a reminder at the wrong wall-clock hour beats none.
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ));
    _initialized = true;
  }

  /// Whether the OS will actually display notifications (Android 13+ can
  /// revoke the permission after the initial grant).
  Future<bool> areNotificationsEnabled() async {
    await _ensureInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? true;
  }

  /// Returns true when notifications may be shown. On Android 13+ this pops
  /// the runtime permission dialog (the "lightweight onboarding" of PRD §36).
  Future<bool> ensurePermission() async {
    await _ensureInitialized();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission();
    return granted ?? true; // iOS path: darwin permission requested at init.
  }

  /// Replaces the whole reminder set: cancels everything, then schedules one
  /// weekly notification per reminder. Called on every schedule/settings
  /// change so reminders always mirror the current plan (PLAN §5 M5).
  Future<void> applyReminders(List<ScheduledReminder> reminders) async {
    await _ensureInitialized();
    await _plugin.cancelAll();
    final details = const NotificationDetails(android: _channel);
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        r.body,
        r.firstFireAt,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  /// Removes every scheduled reminder (e.g. reminders turned off).
  Future<void> cancelAllReminders() async {
    await _ensureInitialized();
    await _plugin.cancelAll();
  }
}
