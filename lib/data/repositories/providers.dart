import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../seed/seed_loader.dart';
import 'session_repository.dart';
import 'settings_repository.dart';
import 'workout_repository.dart';

/// App-wide database instance; opened lazily on first use.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final workoutRepositoryProvider =
    Provider<WorkoutRepository>((ref) => WorkoutRepository(ref.watch(appDatabaseProvider)));

final sessionRepositoryProvider =
    Provider<SessionRepository>((ref) => SessionRepository(ref.watch(appDatabaseProvider)));

final settingsRepositoryProvider =
    Provider<SettingsRepository>((ref) => SettingsRepository(ref.watch(appDatabaseProvider)));

/// Runs the default-program seed exactly once per install (PRD §43).
final seedProvider = FutureProvider<void>((ref) async {
  await SeedLoader.seedFromAssets(ref.watch(appDatabaseProvider));
});

/// Player configuration read from user settings (PRD §23/§26; defaults per
/// PRD §26: countdown, sound, and vibration all ON).
class PlayerSettings {
  final bool prepEnabled;
  final int prepSeconds;
  final bool soundEnabled;
  final bool vibrationEnabled;

  const PlayerSettings({
    required this.prepEnabled,
    required this.prepSeconds,
    required this.soundEnabled,
    required this.vibrationEnabled,
  });
}

/// Parses the raw `app_settings` key-value map into [PlayerSettings].
/// Missing keys keep the PRD §23/§26 defaults (countdown/sound/vibration ON,
/// 5-second prep).
PlayerSettings parsePlayerSettings(Map<String, String> map) {
  return PlayerSettings(
    prepEnabled: map[SettingsRepository.prepEnabledKey] != '0',
    prepSeconds: int.tryParse(map[SettingsRepository.prepSecondsKey] ?? '') ?? 5,
    soundEnabled: map[SettingsRepository.soundEnabledKey] != '0',
    vibrationEnabled: map[SettingsRepository.vibrationEnabledKey] != '0',
  );
}

final playerSettingsProvider = StreamProvider<PlayerSettings>((ref) {
  return ref.watch(settingsRepositoryProvider).watchAll().map(parsePlayerSettings);
});

/// Active session, if a workout is currently running.
final activeSessionProvider = StreamProvider<SessionRow?>((ref) {
  return ref.watch(sessionRepositoryProvider).watchActiveSession();
});
