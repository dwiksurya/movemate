import '../model/models.dart';
import 'player_step.dart';

/// Player configuration derived from user settings (PRD §23).
class PlayerConfig {
  final bool prepEnabled;
  final int prepSeconds;

  const PlayerConfig({this.prepEnabled = true, this.prepSeconds = 5});

  static const defaultConfig = PlayerConfig();
}

/// Expands a workout into a linear step queue (PLAN §3.2):
///
/// - one prep countdown before the first set of each exercise;
/// - one work step per set — two (left, right) for per-side exercises,
///   one set is done only after both sides (PRD §21);
/// - one rest after every set, except after the very last set (PRD §22);
/// - a terminal [CompletedStep].
class QueueBuilder {
  const QueueBuilder._();

  static List<PlayerStep> build(
    List<WorkoutExercise> exercises, {
    PlayerConfig config = PlayerConfig.defaultConfig,
  }) {
    final queue = <PlayerStep>[];

    for (var i = 0; i < exercises.length; i++) {
      final ex = exercises[i];

      if (config.prepEnabled && config.prepSeconds > 0) {
        queue.add(PrepStep(
          exerciseIndex: i,
          seconds: config.prepSeconds,
          exerciseName: ex.name,
        ));
      }

      for (var set = 1; set <= ex.sets; set++) {
        final isVeryLastSet =
            i == exercises.length - 1 && set == ex.sets;

        switch (ex.mode) {
          case WorkoutMode.perSide:
            queue.add(WorkStep(
              exerciseIndex: i,
              setNumber: set,
              exerciseName: ex.name,
              mode: WorkoutMode.perSide,
              side: Side.left,
              targetReps: ex.reps,
              targetDurationSec: ex.durationSec,
              totalSets: ex.sets,
            ));
            queue.add(WorkStep(
              exerciseIndex: i,
              setNumber: set,
              exerciseName: ex.name,
              mode: WorkoutMode.perSide,
              side: Side.right,
              targetReps: ex.reps,
              targetDurationSec: ex.durationSec,
              totalSets: ex.sets,
            ));
          case WorkoutMode.reps || WorkoutMode.duration:
            queue.add(WorkStep(
              exerciseIndex: i,
              setNumber: set,
              exerciseName: ex.name,
              mode: ex.mode,
              targetReps: ex.reps,
              targetDurationSec: ex.durationSec,
              totalSets: ex.sets,
            ));
        }

        if (!isVeryLastSet) {
          queue.add(RestStep(exerciseIndex: i, seconds: ex.restSec));
        }
      }
    }

    queue.add(const CompletedStep());
    _attachRestPreviews(queue);
    return queue;
  }

  /// Fills each rest step with a preview of the next work step
  /// ("Next: Squat — Set 2", PRD §22).
  static void _attachRestPreviews(List<PlayerStep> queue) {
    for (var i = 0; i < queue.length; i++) {
      final step = queue[i];
      if (step is! RestStep) continue;

      WorkStep? next;
      for (var j = i + 1; j < queue.length; j++) {
        final candidate = queue[j];
        if (candidate is WorkStep) {
          next = candidate;
          break;
        }
      }
      queue[i] = RestStep(
        exerciseIndex: step.exerciseIndex,
        seconds: step.seconds,
        nextExerciseName: next?.exerciseName,
        nextSetNumber: next?.setNumber ?? 0,
      );
    }
  }
}
