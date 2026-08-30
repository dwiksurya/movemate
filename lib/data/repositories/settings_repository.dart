import '../db/database.dart';

/// Key-value access to user preferences in `app_settings`
/// (PLAN §4.1: sound, vibration, countdown, prep_sec, reminders, theme…).
class SettingsRepository {
  static const userNameKey = 'user_name';
  static const prepEnabledKey = 'prep_enabled';
  static const prepSecondsKey = 'prep_seconds';
  static const soundEnabledKey = 'sound_enabled';
  static const vibrationEnabledKey = 'vibration_enabled';

  // Reminders (PRD §36).
  static const reminderEnabledKey = 'reminder_enabled';
  static const reminderOffsetMinKey = 'reminder_offset_min';

  /// Planned workout start, minutes since midnight (schedule slots have no
  /// time of day, so reminders need one anchor time).
  static const workoutTimeMinKey = 'workout_time_min';

  /// 'system' | 'light' | 'dark'.
  static const themeModeKey = 'theme_mode';

  final AppDatabase _db;
  SettingsRepository(this._db);

  /// Live view of all settings — UI toggles propagate without invalidation.
  Stream<Map<String, String>> watchAll() {
    return _db.select(_db.appSettings).watch().map(
          (rows) => {for (final r in rows) r.key: r.value},
        );
  }

  Future<void> setBool(String key, bool value) =>
      _upsert(key, value ? '1' : '0');

  Future<void> setInt(String key, int value) => _upsert(key, '$value');

  Future<void> setString(String key, String value) => _upsert(key, value);

  /// Removes a key so it falls back to its default (e.g. clearing the name).
  Future<void> remove(String key) =>
      (_db.delete(_db.appSettings)..where((t) => t.key.equals(key))).go();

  Future<void> _upsert(String key, String value) {
    return _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));
  }
}
