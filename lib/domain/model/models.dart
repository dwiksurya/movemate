/// Core domain entities shared across layers (PLAN §2.3: domain has no
/// Flutter dependencies).
library;

/// How a workout exercise is executed (PRD §15).
enum WorkoutMode { reps, duration, perSide }

/// Which side of a per-side exercise a work step targets (PRD §21).
enum Side { none, left, right }

/// Lifecycle of a workout session.
enum SessionStatus { active, completed, finishedEarly }

class Workout {
  final String id;
  final String name;
  final String? description;
  final String? notes;
  final bool isDefault;

  /// Scheduled weekdays, 1 = Monday .. 7 = Sunday.
  final List<int> weekdays;

  const Workout({
    required this.id,
    required this.name,
    this.description,
    this.notes,
    required this.isDefault,
    required this.weekdays,
  });
}

/// An exercise inside a workout, with the user's own configuration
/// (PRD §44: catalog data lives in ExerciseDB, config belongs to the user).
class WorkoutExercise {
  final String id;
  final String workoutId;

  /// ExerciseDB catalog id; null until the exercise has been matched to the
  /// catalog (M1). Seed exercises start unresolved (PLAN §4.2).
  final String? exerciseDbId;

  /// Denormalized so unresolved exercises still display in lists and player.
  final String name;
  final int sortOrder;
  final int sets;
  final WorkoutMode mode;
  final int? reps;
  final int? durationSec;
  final int restSec;
  final bool unresolved;

  const WorkoutExercise({
    required this.id,
    required this.workoutId,
    required this.exerciseDbId,
    required this.name,
    required this.sortOrder,
    required this.sets,
    required this.mode,
    required this.reps,
    required this.durationSec,
    required this.restSec,
    required this.unresolved,
  });

  bool get isTimed => mode == WorkoutMode.duration;
}
