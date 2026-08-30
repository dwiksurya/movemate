import 'dart:math';

import 'package:drift/drift.dart';

import '../../domain/model/models.dart';
import '../db/database.dart';

/// A workout together with its ordered exercises.
class WorkoutWithExercises {
  final Workout workout;
  final List<WorkoutExercise> exercises;

  const WorkoutWithExercises({required this.workout, required this.exercises});
}

/// One entry of the weekly grid (PRD §30): a slot plus its workout name.
class ScheduleEntry {
  final String slotId;
  final int weekday;
  final String workoutId;
  final String workoutName;
  final bool isDefault;

  const ScheduleEntry({
    required this.slotId,
    required this.weekday,
    required this.workoutId,
    required this.workoutName,
    required this.isDefault,
  });
}

/// A routine as shown in the Workouts tab list.
class WorkoutSummary {
  final Workout workout;
  final int exerciseCount;

  const WorkoutSummary({required this.workout, required this.exerciseCount});
}

class WorkoutRepository {
  final AppDatabase db;

  WorkoutRepository(this.db);

  // ---------------------------------------------------------------- reads

  /// The workout scheduled on [weekday] (1 = Monday .. 7 = Sunday), if any.
  Future<WorkoutWithExercises?> findWorkoutForWeekday(int weekday) async {
    final slot = await (db.select(db.scheduleSlots)
          ..where((t) => t.weekday.equals(weekday))
          ..orderBy([(t) => OrderingTerm.asc(t.weekday)])
          ..limit(1))
        .getSingleOrNull();
    if (slot == null) return null;
    return loadWorkout(slot.workoutId);
  }

  /// The next scheduled workout after [weekday], wrapping around the week.
  Future<Workout?> findNextWorkout(int weekday) async {
    Future<Workout?> find(bool afterToday) async {
      final query = db.select(db.scheduleSlots).join([
        innerJoin(db.workouts, db.workouts.id.equalsExp(db.scheduleSlots.workoutId)),
      ])
        ..orderBy([OrderingTerm.asc(db.scheduleSlots.weekday)])
        ..limit(1);
      if (afterToday) {
        query.where(db.scheduleSlots.weekday.isBiggerThanValue(weekday));
      } else {
        query.where(db.scheduleSlots.weekday.isSmallerOrEqualValue(weekday));
      }
      final row = await query.getSingleOrNull();
      if (row == null) return null;
      final w = row.readTable(db.workouts);
      return Workout(
        id: w.id,
        name: w.name,
        description: w.description,
        isDefault: w.isDefault,
        weekdays: [row.readTable(db.scheduleSlots).weekday],
      );
    }

    return await find(true) ?? await find(false);
  }

  Future<WorkoutWithExercises?> loadWorkout(String id) async {
    final w = await (db.select(db.workouts)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (w == null) return null;

    final exRows = await (db.select(db.workoutExercises)
          ..where((t) => t.workoutId.equals(id))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
    final slotRows = await (db.select(db.scheduleSlots)
          ..where((t) => t.workoutId.equals(id))
          ..orderBy([(t) => OrderingTerm.asc(t.weekday)]))
        .get();

    return WorkoutWithExercises(
      workout: Workout(
        id: w.id,
        name: w.name,
        description: w.description,
        notes: w.notes,
        isDefault: w.isDefault,
        weekdays: slotRows.map((s) => s.weekday).toList(),
      ),
      exercises: exRows
          .map((e) => WorkoutExercise(
                id: e.id,
                workoutId: e.workoutId,
                exerciseDbId: e.exerciseDbId,
                name: e.name,
                sortOrder: e.sortOrder,
                sets: e.sets,
                mode: e.mode,
                reps: e.reps,
                durationSec: e.durationSec,
                restSec: e.restSec,
                unresolved: e.unresolved,
              ))
          .toList(),
    );
  }

  /// Reactive load for the editor screen.
  Stream<WorkoutWithExercises?> watchWorkout(String id) {
    final select = db.select(db.workouts)..where((t) => t.id.equals(id));
    return select.watchSingleOrNull().asyncMap((w) async {
      if (w == null) return null;
      final loaded = await loadWorkout(id);
      return loaded;
    });
  }

  /// All routines for the Workouts tab, defaults first, then by creation.
  Stream<List<WorkoutSummary>> watchWorkouts() {
    final countExp = db.workoutExercises.id.count();
    final query = db.select(db.workouts).join([
      leftOuterJoin(db.workoutExercises,
          db.workoutExercises.workoutId.equalsExp(db.workouts.id)),
    ])
      ..groupBy([db.workouts.id])
      ..addColumns([countExp])
      ..orderBy([
        OrderingTerm.desc(db.workouts.isDefault),
        OrderingTerm.asc(db.workouts.createdAt),
      ]);

    return query.watch().map((rows) => rows.map((row) {
          final w = row.readTable(db.workouts);
          return WorkoutSummary(
            workout: Workout(
              id: w.id,
              name: w.name,
              description: w.description,
              notes: w.notes,
              isDefault: w.isDefault,
              weekdays: const [],
            ),
            exerciseCount: row.read(countExp) ?? 0,
          );
        }).toList());
  }

  /// Live weekly schedule for the grid on the Workouts tab (PRD §30).
  Stream<List<ScheduleEntry>> watchSchedule() {
    final query = db.select(db.scheduleSlots).join([
      innerJoin(db.workouts, db.workouts.id.equalsExp(db.scheduleSlots.workoutId)),
    ])
      ..orderBy([
        OrderingTerm.asc(db.scheduleSlots.weekday),
        OrderingTerm.asc(db.workouts.name),
      ]);
    return query.watch().map((rows) => rows.map((row) {
          final s = row.readTable(db.scheduleSlots);
          final w = row.readTable(db.workouts);
          return ScheduleEntry(
            slotId: s.id,
            weekday: s.weekday,
            workoutId: w.id,
            workoutName: w.name,
            isDefault: w.isDefault,
          );
        }).toList());
  }

  // ------------------------------------------------------- workout CRUD

  Future<String> createWorkout({
    required String name,
    String? description,
    String? notes,
    List<int> weekdays = const [],
  }) async {
    final id = _newId('wkt');
    await db.into(db.workouts).insert(WorkoutsCompanion.insert(
          id: id,
          name: name,
          description: Value(description),
          notes: Value(notes),
        ));
    await setWorkoutDays(id, weekdays);
    return id;
  }

  Future<void> updateWorkoutMeta(
    String id, {
    required String name,
    String? description,
    String? notes,
  }) async {
    await (db.update(db.workouts)..where((t) => t.id.equals(id))).write(
      WorkoutsCompanion(
        name: Value(name),
        description: Value(description),
        notes: Value(notes),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Replaces the day assignment of [workoutId] (PRD §30: move/add days).
  Future<void> setWorkoutDays(String workoutId, List<int> weekdays) async {
    await db.transaction(() async {
      await (db.delete(db.scheduleSlots)
            ..where((t) => t.workoutId.equals(workoutId)))
          .go();
      for (final day in weekdays.toSet().toList()..sort()) {
        await db.into(db.scheduleSlots).insert(ScheduleSlotsCompanion.insert(
              id: _newId('slot'),
              workoutId: workoutId,
              weekday: day,
            ));
      }
    });
  }

  /// Adds [workoutId] to [weekday] unless it is already scheduled there.
  Future<void> addWorkoutToDay(String workoutId, int weekday) async {
    final existing = await (db.select(db.scheduleSlots)
          ..where((t) => t.workoutId.equals(workoutId) &
              t.weekday.equals(weekday)))
        .getSingleOrNull();
    if (existing != null) return;
    await db.into(db.scheduleSlots).insert(ScheduleSlotsCompanion.insert(
          id: _newId('slot'),
          workoutId: workoutId,
          weekday: weekday,
        ));
  }

  Future<void> removeSlot(String slotId) async {
    await (db.delete(db.scheduleSlots)..where((t) => t.id.equals(slotId))).go();
  }

  /// Moves a workout from one weekday to another (PRD §30: move workout).
  Future<void> moveSlot(String slotId, int toWeekday) async {
    await (db.update(db.scheduleSlots)..where((t) => t.id.equals(slotId)))
        .write(ScheduleSlotsCompanion(weekday: Value(toWeekday)));
  }

  /// Duplicate with a " Copy" suffix (PRD §32); copies exercises and days.
  Future<String> duplicateWorkout(String workoutId) async {
    final source = await loadWorkout(workoutId);
    if (source == null) throw StateError('Workout $workoutId not found');
    return createWorkout(
      name: '${source.workout.name} Copy',
      description: source.workout.description,
      notes: source.workout.notes,
      weekdays: List.of(source.workout.weekdays),
    ).then((newId) async {
      for (final e in source.exercises) {
        await addExercise(
          workoutId: newId,
          name: e.name,
          exerciseDbId: e.exerciseDbId,
          unresolved: e.unresolved,
          sets: e.sets,
          mode: e.mode,
          reps: e.reps,
          durationSec: e.durationSec,
          restSec: e.restSec,
        );
      }
      return newId;
    });
  }

  /// Deletes the workout and everything that depends on it. Past sessions of
  /// this workout are removed as well — an MVP trade-off (PLAN §5 M2).
  Future<void> deleteWorkout(String workoutId) async {
    await db.transaction(() async {
      await (db.delete(db.setResults)..where(
              (t) => t.sessionId.isInQuery(
                  db.sessions.selectOnly()
                    ..addColumns([db.sessions.id])
                    ..where(db.sessions.workoutId.equals(workoutId)))))
          .go();
      await (db.delete(db.sessions)
            ..where((t) => t.workoutId.equals(workoutId)))
          .go();
      await (db.delete(db.workoutExercises)
            ..where((t) => t.workoutId.equals(workoutId)))
          .go();
      await (db.delete(db.scheduleSlots)
            ..where((t) => t.workoutId.equals(workoutId)))
          .go();
      await (db.delete(db.workouts)..where((t) => t.id.equals(workoutId)))
          .go();
    });
  }

  // ---------------------------------------------------- exercise CRUD

  /// Appends an exercise at the end of the workout. [exerciseDbId] comes from
  /// the library picker; the caller is expected to have prefetched the detail
  /// (PLAN §4.3). Without an id the exercise is stored as unresolved.
  Future<String> addExercise({
    required String workoutId,
    required String name,
    String? exerciseDbId,
    bool unresolved = false,
    int sets = 3,
    WorkoutMode mode = WorkoutMode.reps,
    int? reps = 10,
    int? durationSec = 45,
    int restSec = 60,
  }) async {
    final id = _newId('wex');
    await db.into(db.workoutExercises).insert(WorkoutExercisesCompanion.insert(
          id: id,
          workoutId: workoutId,
          exerciseDbId: Value(exerciseDbId),
          name: name,
          sortOrder: await _nextSortOrder(workoutId),
          sets: sets,
          mode: mode,
          reps: Value(reps),
          durationSec: Value(durationSec),
          restSec: restSec,
          unresolved: Value(unresolved || exerciseDbId == null),
        ));
    return id;
  }

  /// Overwrites the full configuration of one exercise (PRD §15). Fields are
  /// written unconditionally so a mode switch (e.g. reps → duration) clears
  /// the now-irrelevant column.
  Future<void> updateExercise(
    String id, {
    required int sets,
    required WorkoutMode mode,
    required int? reps,
    required int? durationSec,
    required int restSec,
  }) async {
    await (db.update(db.workoutExercises)..where((t) => t.id.equals(id)))
        .write(WorkoutExercisesCompanion(
      sets: Value(sets),
      mode: Value(mode),
      reps: Value(reps),
      durationSec: Value(durationSec),
      restSec: Value(restSec),
    ));
  }

  Future<void> deleteExercise(String id) async {
    // Past set results point at this row; drop them first to keep the FK
    // valid. History of the remaining exercises is untouched.
    await db.transaction(() async {
      await (db.delete(db.setResults)
            ..where((t) => t.workoutExerciseId.equals(id)))
          .go();
      await (db.delete(db.workoutExercises)..where((t) => t.id.equals(id)))
          .go();
    });
  }

  /// Applies a new order to the workout's exercises (drag & drop, PRD §13).
  Future<void> reorderExercises(
      String workoutId, List<String> orderedIds) async {
    await db.transaction(() async {
      for (var i = 0; i < orderedIds.length; i++) {
        await (db.update(db.workoutExercises)
              ..where((t) => t.id.equals(orderedIds[i])))
            .write(WorkoutExercisesCompanion(sortOrder: Value(i)));
      }
    });
  }

  Future<int> _nextSortOrder(String workoutId) async {
    final maxExp = db.workoutExercises.sortOrder.max();
    final query = db.selectOnly(db.workoutExercises)
      ..addColumns([maxExp])
      ..where(db.workoutExercises.workoutId.equals(workoutId));
    final row = await query.getSingle();
    return (row.read(maxExp) ?? -1) + 1;
  }
}

final _random = Random();

String _newId(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}_'
    '${_random.nextInt(0xFFFFFFFF).toRadixString(36)}';
