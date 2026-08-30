import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/db/database.dart';
import 'package:movemate/data/repositories/workout_repository.dart';
import 'package:movemate/domain/model/models.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = WorkoutRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('WorkoutRepository.createWorkout', () {
    test('creates the workout and its day slots', () async {
      final id = await repo.createWorkout(
        name: 'Upper Body A',
        description: 'Push focus',
        notes: 'Warm up first',
        weekdays: [1, 3],
      );

      final loaded = await repo.loadWorkout(id);
      expect(loaded, isNotNull);
      expect(loaded!.workout.name, 'Upper Body A');
      expect(loaded.workout.description, 'Push focus');
      expect(loaded.workout.notes, 'Warm up first');
      expect(loaded.workout.weekdays, [1, 3]);
    });
  });

  group('WorkoutRepository.exercise CRUD', () {
    late String workoutId;

    setUp(() async {
      workoutId = await repo.createWorkout(name: 'Full Body');
    });

    test('addExercise appends in sort order and stores the catalog id',
        () async {
      final first = await repo.addExercise(
          workoutId: workoutId, name: 'Squat', exerciseDbId: 'exr_1');
      final second = await repo.addExercise(workoutId: workoutId, name: 'Plank');

      final loaded = await repo.loadWorkout(workoutId);
      expect(loaded!.exercises.map((e) => e.name), ['Squat', 'Plank']);
      expect(loaded.exercises[0].exerciseDbId, 'exr_1');
      expect(loaded.exercises[0].unresolved, isFalse);
      // No catalog id → unresolved (PLAN §4.2).
      expect(loaded.exercises[1].unresolved, isTrue);

      expect(first, isNot(second));
    });

    test('updateExercise clears the other mode column on mode switch',
        () async {
      final id = await repo.addExercise(
          workoutId: workoutId,
          name: 'Plank',
          mode: WorkoutMode.duration,
          reps: null,
          durationSec: 45);

      await repo.updateExercise(
        id,
        sets: 3,
        mode: WorkoutMode.reps,
        reps: 12,
        durationSec: null,
        restSec: 30,
      );

      final row = await (db.select(db.workoutExercises)
            ..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.mode, WorkoutMode.reps);
      expect(row.reps, 12);
      expect(row.durationSec, isNull);
      expect(row.restSec, 30);
    });

    test('reorderExercises rewrites sortOrder', () async {
      final a = await repo.addExercise(workoutId: workoutId, name: 'A');
      final b = await repo.addExercise(workoutId: workoutId, name: 'B');
      await repo.addExercise(workoutId: workoutId, name: 'C');

      await repo.reorderExercises(workoutId, [b, a]);

      final loaded = await repo.loadWorkout(workoutId);
      expect(loaded!.exercises.map((e) => e.name).toList(), ['B', 'A', 'C']);
    });

    test('deleteExercise removes dependent set results but keeps the rest',
        () async {
      final a = await repo.addExercise(workoutId: workoutId, name: 'A');
      final b = await repo.addExercise(workoutId: workoutId, name: 'B');

      // Simulate a past session with set results for both exercises.
      final sessionId = 'sess_1';
      await db.into(db.sessions).insert(SessionsCompanion.insert(
            id: sessionId,
            workoutId: workoutId,
            startedAt: DateTime.now(),
            status: SessionStatus.completed,
          ));
      for (final exId in [a, b]) {
        await db.into(db.setResults).insert(SetResultsCompanion.insert(
              id: 'set_$exId',
              sessionId: sessionId,
              workoutExerciseId: exId,
              setNumber: 1,
              side: Side.none,
              completed: true,
            ));
      }

      await repo.deleteExercise(a);

      final remaining = await db.select(db.setResults).get();
      expect(remaining.length, 1);
      expect(remaining.single.workoutExerciseId, b);
    });
  });

  group('WorkoutRepository.schedule', () {
    test('setWorkoutDays replaces slots; addWorkoutToDay is idempotent',
        () async {
      final id = await repo.createWorkout(name: 'A', weekdays: [1, 3]);
      await repo.setWorkoutDays(id, [5]);
      expect((await repo.loadWorkout(id))!.workout.weekdays, [5]);

      await repo.addWorkoutToDay(id, 5);
      await repo.addWorkoutToDay(id, 6);
      expect((await repo.loadWorkout(id))!.workout.weekdays, [5, 6]);
    });

    test('moveSlot moves a workout between days', () async {
      final id = await repo.createWorkout(name: 'A', weekdays: [1]);
      final slot = await (db.select(db.scheduleSlots)
            ..where((t) => t.workoutId.equals(id)))
          .getSingle();

      await repo.moveSlot(slot.id, 4);

      final entry = (await repo.watchSchedule().first)
          .singleWhere((e) => e.workoutId == id);
      expect(entry.weekday, 4);
    });

    test('findWorkoutForWeekday picks up schedule changes', () async {
      final id = await repo.createWorkout(name: 'A', weekdays: [2]);
      final found = await repo.findWorkoutForWeekday(2);
      expect(found, isNotNull);
      expect(found!.workout.id, id);
    });
  });

  group('WorkoutRepository.duplicateWorkout', () {
    test('copies name with " Copy" suffix, exercises, and days', () async {
      final id = await repo.createWorkout(
          name: 'Full Body A', weekdays: [1, 3]);
      await repo.addExercise(
          workoutId: id,
          name: 'Squat',
          exerciseDbId: 'exr_1',
          sets: 4,
          mode: WorkoutMode.reps,
          reps: 8,
          durationSec: null,
          restSec: 90);
      await repo.addExercise(
          workoutId: id,
          name: 'Plank',
          mode: WorkoutMode.duration,
          reps: null,
          durationSec: 45,
          restSec: 30);

      final copyId = await repo.duplicateWorkout(id);
      expect(copyId, isNot(id));

      final copy = await repo.loadWorkout(copyId);
      expect(copy!.workout.name, 'Full Body A Copy');
      expect(copy.workout.weekdays, [1, 3]);
      expect(copy.exercises.length, 2);
      expect(copy.exercises[0].name, 'Squat');
      expect(copy.exercises[0].sets, 4);
      expect(copy.exercises[0].exerciseDbId, 'exr_1');
      expect(copy.exercises[1].mode, WorkoutMode.duration);
      expect(copy.exercises[1].durationSec, 45);
    });
  });

  group('WorkoutRepository.deleteWorkout', () {
    test('removes workout, exercises, slots, sessions, and set results',
        () async {
      final id = await repo.createWorkout(name: 'A', weekdays: [1]);
      final exId = await repo.addExercise(workoutId: id, name: 'Squat');
      final sessionId = 'sess_1';
      await db.into(db.sessions).insert(SessionsCompanion.insert(
            id: sessionId,
            workoutId: id,
            startedAt: DateTime.now(),
            status: SessionStatus.active,
            currentStepIndex: const Value(3),
            currentStepRemainingMs: const Value(42000),
          ));
      await db.into(db.setResults).insert(SetResultsCompanion.insert(
            id: 'set_1',
            sessionId: sessionId,
            workoutExerciseId: exId,
            setNumber: 1,
            side: Side.none,
            completed: true,
          ));

      await repo.deleteWorkout(id);

      expect(await repo.loadWorkout(id), isNull);
      expect(await db.select(db.workoutExercises).get(), isEmpty);
      expect(await db.select(db.scheduleSlots).get(), isEmpty);
      expect(await db.select(db.sessions).get(), isEmpty);
      expect(await db.select(db.setResults).get(), isEmpty);
    });
  });

  group('WorkoutRepository.watchWorkouts', () {
    test('reports exercise counts and orders defaults first', () async {
      final custom = await repo.createWorkout(name: 'Custom');
      await repo.addExercise(workoutId: custom, name: 'Squat');
      // Direct insert so the default flag can be set (createWorkout never
      // creates defaults).
      await db.into(db.workouts).insert(WorkoutsCompanion.insert(
            id: 'default_1',
            name: 'Full Body A',
            isDefault: const Value(true),
          ));

      final list = await repo.watchWorkouts().first;
      expect(list.first.workout.id, 'default_1');
      expect(list.first.workout.isDefault, isTrue);
      expect(list.first.workout.name, 'Full Body A');
      expect(list.last.workout.id, custom);
      expect(list.last.exerciseCount, 1);
    });
  });
}
