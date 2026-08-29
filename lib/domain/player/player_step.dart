import '../model/models.dart';

/// One unit of the flattened workout queue (PLAN §3.2).
///
/// A workout is expanded into a linear list of steps:
/// prep → work → rest → work → rest → … → completed.
sealed class PlayerStep {
  final int exerciseIndex;

  /// Set number for work steps; 0 for prep/rest/completed steps.
  int get setNumber => 0;

  const PlayerStep({required this.exerciseIndex});

  /// Timed steps count down automatically; rep-based work steps have zero
  /// duration and advance only when the user taps Complete Set.
  Duration get duration => Duration.zero;
}

/// Preparation countdown before an exercise begins (PRD §23).
class PrepStep extends PlayerStep {
  final int seconds;
  final String exerciseName;

  const PrepStep({
    required super.exerciseIndex,
    required this.seconds,
    required this.exerciseName,
  });

  @override
  Duration get duration => Duration(seconds: seconds);
}

/// One set (or one side of a per-side set) of an exercise.
class WorkStep extends PlayerStep {
  @override
  final int setNumber;
  final String exerciseName;
  final WorkoutMode mode;
  final Side side;
  final int? targetReps;
  final int? targetDurationSec;
  final int totalSets;

  const WorkStep({
    required super.exerciseIndex,
    required this.setNumber,
    required this.exerciseName,
    required this.mode,
    this.side = Side.none,
    required this.targetReps,
    required this.targetDurationSec,
    required this.totalSets,
  });

  bool get isTimed => mode == WorkoutMode.duration;
  bool get isPerSide => mode == WorkoutMode.perSide;

  @override
  Duration get duration =>
      isTimed ? Duration(seconds: targetDurationSec ?? 0) : Duration.zero;
}

/// Rest between sets/exercises (PRD §22).
class RestStep extends PlayerStep {
  final int seconds;
  final String? nextExerciseName;
  final int nextSetNumber;

  const RestStep({
    required super.exerciseIndex,
    required this.seconds,
    this.nextExerciseName,
    this.nextSetNumber = 0,
  });

  @override
  Duration get duration => Duration(seconds: seconds);
}

/// Terminal step marking the end of the queue.
class CompletedStep extends PlayerStep {
  const CompletedStep() : super(exerciseIndex: -1);
}
