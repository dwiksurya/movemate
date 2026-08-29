import 'package:drift/drift.dart';

import '../../domain/model/models.dart';
import '../db/database.dart';


/// A workout together with its ordered exercises.
class WorkoutWithExercises {
  final Workout workout;
  final List<WorkoutExercise> exercises;

  const WorkoutWithExercises({required this.workout, required this.exercises});
}

class WorkoutRepository {
  final AppDatabase db;

  WorkoutRepository(this.db);

  /// The workout scheduled on [weekday] (1 = Monday .. 7 = Sunday), if any.
  Future<WorkoutWithExercises?> findWorkoutForWeekday(int weekday) async {
    final slot = await (db.select(db.scheduleSlots)
          ..where((t) => t.weekday.equals(weekday))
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
}
