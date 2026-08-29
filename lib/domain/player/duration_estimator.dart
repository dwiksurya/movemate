import '../model/models.dart';

/// Rough duration estimate for a workout, used on Home ("30 min", PRD §6).
///
/// Rep-based sets are estimated at 3 seconds per rep ( tempo + set-up);
/// time-based sets use their configured duration; every set is followed by
/// its configured rest.
class DurationEstimator {
  const DurationEstimator._();

  static int estimateWorkoutSeconds(List<WorkoutExercise> exercises) {
    var total = 0;
    for (final ex in exercises) {
      final workSec = switch (ex.mode) {
        WorkoutMode.duration => ex.durationSec ?? 0,
        _ => (ex.reps ?? 10) * 3,
      };
      total += ex.sets * (workSec + ex.restSec);
    }
    return total;
  }
}
