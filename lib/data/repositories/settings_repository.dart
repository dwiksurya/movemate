import '../db/database.dart';

/// Key-value access to user preferences in `app_settings`
/// (PLAN §4.1: sound, vibration, countdown, prep_sec, …).
class SettingsRepository {
  static const prepEnabledKey = 'prep_enabled';
  static const prepSecondsKey = 'prep_seconds';
  static const soundEnabledKey = 'sound_enabled';
  static const vibrationEnabledKey = 'vibration_enabled';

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

  Future<void> _upsert(String key, String value) {
    return _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));
  }
}
