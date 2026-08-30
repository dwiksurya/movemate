import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/workout_repository.dart';

/// All routines for the Workouts tab (PLAN §5 M2 item 1).
final workoutsListProvider =
    StreamProvider.autoDispose<List<WorkoutSummary>>((ref) {
  return ref.watch(workoutRepositoryProvider).watchWorkouts();
});

/// Live weekly schedule for the 7-day grid (PRD §30).
final weeklyScheduleProvider =
    StreamProvider.autoDispose<List<ScheduleEntry>>((ref) {
  return ref.watch(workoutRepositoryProvider).watchSchedule();
});

/// Full detail of one workout, reactive.
final workoutDetailProvider = StreamProvider.autoDispose
    .family<WorkoutWithExercises?, String>((ref, id) {
  return ref.watch(workoutRepositoryProvider).watchWorkout(id);
});
