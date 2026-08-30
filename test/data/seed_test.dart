import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/db/database.dart';
import 'package:movemate/data/seed/seed_loader.dart';
import 'package:movemate/domain/model/models.dart';

void main() {
  late AppDatabase db;
  late String seedJson;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    // Test the real shipped fixture, not a copy (PLAN §4.2).
    seedJson = File('assets/seed/default_program.json').readAsStringSync();
  });

  tearDown(() async {
    await db.close();
  });

  group('SeedLoader — default program (PRD §42/§43)', () {
    test('seeds 3 default workouts on Mon/Wed/Fri exactly once', () async {
      await SeedLoader.seedFromString(db, seedJson);

      final workouts = await db.select(db.workouts).get();
      expect(workouts.length, 3);
      expect(workouts.every((w) => w.isDefault), isTrue);

      final slots = await db.select(db.scheduleSlots).get();
      expect(slots.map((s) => s.weekday).toSet(), {1, 3, 5}); // Mon, Wed, Fri

      final exercises = await db.select(db.workoutExercises).get();
      expect(exercises.length, 15); // 5 exercises × 3 workouts

      final flag = await db.select(db.appMeta).get();
      expect(flag.any((r) => r.key == 'default_seeded' && r.value == '1'),
          isTrue);

      // Running the seed again must be a no-op (PRD §43: never re-seed).
      await SeedLoader.seedFromString(db, seedJson);
      expect((await db.select(db.workouts).get()).length, 3);
      expect((await db.select(db.workoutExercises).get()).length, 15);
    });

    test('Full Body A matches the PRD §42 configuration', () async {
      await SeedLoader.seedFromString(db, seedJson);

      final workout = await (db.select(db.workouts)
            ..where((t) => t.name.equals('Full Body A')))
          .getSingle();
      final exercises = await (db.select(db.workoutExercises)
            ..where((t) => t.workoutId.equals(workout.id))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

      expect(exercises.map((e) => e.name).toList(), [
        'Squat',
        'Dumbbell Shoulder Press',
        'Dumbbell Row',
        'Biceps Curl',
        'Plank',
      ]);
      expect(exercises[0].sets, 3);
      expect(exercises[0].reps, 10);
      expect(exercises[0].restSec, 60);
      expect(exercises[3].reps, 12);
      expect(exercises[3].restSec, 45);

      // Plank: time-based, 2 × 30 sec, 30 sec rest (PRD §8).
      final plank = exercises[4];
      expect(plank.mode, WorkoutMode.duration);
      expect(plank.sets, 2);
      expect(plank.durationSec, 30);
      expect(plank.restSec, 30);
    });

    test('Lunges in Full Body B is per-side (PRD §9)', () async {
      await SeedLoader.seedFromString(db, seedJson);

      final workout = await (db.select(db.workouts)
            ..where((t) => t.name.equals('Full Body B')))
          .getSingle();
      final exercises = await (db.select(db.workoutExercises)
            ..where((t) => t.workoutId.equals(workout.id))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

      expect(exercises.first.name, 'Lunges');
      expect(exercises.first.mode, WorkoutMode.perSide);
      expect(exercises.first.reps, 10);
      expect(exercises.first.restSec, 60);
    });

    test('seed ships with curated catalog ids, so rows start resolved',
        () async {
      await SeedLoader.seedFromString(db, seedJson);

      final exercises = await db.select(db.workoutExercises).get();
      expect(exercises.every((e) => e.exerciseDbId != null), isTrue);
      expect(exercises.every((e) => e.unresolved == false), isTrue);
    });
  });
}
