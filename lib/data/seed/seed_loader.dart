import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:uuid/uuid.dart';

import '../db/database.dart';
import '../db/tables.dart';
import '../../domain/model/models.dart';

/// Loads the default program (Full Body A/B/C — PRD §42) on first launch.
///
/// Idempotent by design (PRD §43): guarded by the [defaultSeededKey] meta
/// flag, so the default schedule is created exactly once and never recreated
/// after the user deletes it.
class SeedLoader {
  static const _uuid = Uuid();

  static Future<void> seedFromAssets(AppDatabase db) async {
    final json = await rootBundle.loadString('assets/seed/default_program.json');
    await seedFromString(db, json);
  }

  static Future<void> seedFromString(AppDatabase db, String jsonString) async {
    final seeded = await _meta(db, defaultSeededKey);
    if (seeded == '1') return;

    final data = jsonDecode(jsonString) as Map<String, dynamic>;
    final workouts = (data['workouts'] as List).cast<Map<String, dynamic>>();

    await db.transaction(() async {
      for (final w in workouts) {
        final workoutId = _uuid.v4();
        await db
            .into(db.workouts)
            .insert(WorkoutsCompanion.insert(
              id: workoutId,
              name: w['name'] as String,
              description: Value(w['description'] as String?),
              isDefault: const Value(true),
            ));

        await db.into(db.scheduleSlots).insert(ScheduleSlotsCompanion.insert(
              id: _uuid.v4(),
              workoutId: workoutId,
              weekday: w['weekday'] as int,
            ));

        final exercises = (w['exercises'] as List).cast<Map<String, dynamic>>();
        var order = 0;
        for (final e in exercises) {
          final exerciseDbId = e['exerciseDbId'] as String?;
          await db.into(db.workoutExercises).insert(
                WorkoutExercisesCompanion.insert(
                  id: _uuid.v4(),
                  workoutId: workoutId,
                  exerciseDbId: Value(exerciseDbId),
                  name: e['name'] as String,
                  sortOrder: order++,
                  sets: e['sets'] as int,
                  mode: _parseMode(e['mode'] as String),
                  reps: Value(e['reps'] as int?),
                  durationSec: Value(e['durationSec'] as int?),
                  restSec: e['restSec'] as int,
                  unresolved: Value(exerciseDbId == null),
                ),
              );
        }
      }

      await _setMeta(db, defaultSeededKey, '1');
    });
  }

  /// JSON uses snake_case ("per_side"), enum names are lowerCamelCase.
  static WorkoutMode _parseMode(String raw) {
    final normalized = raw.replaceAll('_', '').toLowerCase();
    return WorkoutMode.values.firstWhere(
      (m) => m.name.toLowerCase() == normalized,
      orElse: () => throw ArgumentError('Unknown workout mode: $raw'),
    );
  }

  static Future<String?> _meta(AppDatabase db, String key) async {
    final row = await (db.select(db.appMeta)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  static Future<void> _setMeta(AppDatabase db, String key, String value) async {
    await db.into(db.appMeta).insertOnConflictUpdate(
          AppMetaCompanion.insert(key: key, value: value),
        );
  }
}
