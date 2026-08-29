import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../seed/seed_loader.dart';
import 'session_repository.dart';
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

/// Runs the default-program seed exactly once per install (PRD §43).
final seedProvider = FutureProvider<void>((ref) async {
  await SeedLoader.seedFromAssets(ref.watch(appDatabaseProvider));
});

/// Player configuration read from user settings (PRD §23 defaults for M0;
/// settings UI arrives in M3).
class PlayerSettings {
  final bool prepEnabled;
  final int prepSeconds;

  const PlayerSettings({required this.prepEnabled, required this.prepSeconds});
}

final playerSettingsProvider = FutureProvider<PlayerSettings>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final rows = await db.select(db.appSettings).get();
  final map = {for (final r in rows) r.key: r.value};
  return PlayerSettings(
    prepEnabled: map['prep_enabled'] != '0',
    prepSeconds: int.tryParse(map['prep_seconds'] ?? '') ?? 5,
  );
});

/// Active session, if a workout is currently running.
final activeSessionProvider = StreamProvider<SessionRow?>((ref) {
  return ref.watch(sessionRepositoryProvider).watchActiveSession();
});
