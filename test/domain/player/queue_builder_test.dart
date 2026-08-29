import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/domain/model/models.dart';
import 'package:movemate/domain/player/player_step.dart';
import 'package:movemate/domain/player/queue_builder.dart';

WorkoutExercise _ex(
  String name, {
  int sets = 3,
  WorkoutMode mode = WorkoutMode.reps,
  int? reps = 10,
  int? durationSec,
  int restSec = 60,
}) {
  return WorkoutExercise(
    id: 'we-$name',
    workoutId: 'w1',
    exerciseDbId: null,
    name: name,
    sortOrder: 0,
    sets: sets,
    mode: mode,
    reps: reps,
    durationSec: durationSec,
    restSec: restSec,
    unresolved: true,
  );
}

void main() {
  group('QueueBuilder — Full Body A shape (PRD §42)', () {
    final exercises = [
      _ex('Squat'),
      _ex('Dumbbell Shoulder Press'),
      _ex('Dumbbell Row'),
      _ex('Biceps Curl', reps: 12, restSec: 45),
      _ex('Plank', sets: 2, mode: WorkoutMode.duration, reps: null,
          durationSec: 30, restSec: 30),
    ];
    final queue = QueueBuilder.build(exercises);

    test('produces preps, work steps, rests and a completed step', () {
      expect(queue.whereType<PrepStep>().length, 5);
      expect(queue.whereType<WorkStep>().length, 14); // 3+3+3+3+2 sets
      expect(queue.whereType<RestStep>().length, 13); // no rest after the very last set
      expect(queue.last, isA<CompletedStep>());
    });

    test('starts with prep then squat set 1', () {
      expect(queue[0], isA<PrepStep>());
      final first = queue[1] as WorkStep;
      expect(first.exerciseName, 'Squat');
      expect(first.setNumber, 1);
      expect(first.totalSets, 3);
      expect(first.side, Side.none);
      expect(first.targetReps, 10);
    });

    test('plank is a timed step of 30 seconds', () {
      final plank = queue.whereType<WorkStep>().last;
      expect(plank.exerciseName, 'Plank');
      expect(plank.isTimed, isTrue);
      expect(plank.targetDurationSec, 30);
      expect(plank.duration, const Duration(seconds: 30));
      expect(plank.totalSets, 2);
    });

    test('rest previews the next work step', () {
      final restAfterSquatSet1 = queue[2] as RestStep;
      expect(restAfterSquatSet1.seconds, 60);
      expect(restAfterSquatSet1.nextExerciseName, 'Squat');
      expect(restAfterSquatSet1.nextSetNumber, 2);

      // Squat: prep(1) + work/rest × 3 → rest after set 3 is at index 6.
      final restAfterSquatSet3 = queue[6] as RestStep;
      expect(restAfterSquatSet3.nextExerciseName, 'Dumbbell Shoulder Press');
      expect(restAfterSquatSet3.nextSetNumber, 1);
    });

    test('prep can be disabled via config', () {
      final noPrep = QueueBuilder.build(
        exercises,
        config: const PlayerConfig(prepEnabled: false),
      );
      expect(noPrep.whereType<PrepStep>(), isEmpty);
      expect(noPrep.first, isA<WorkStep>());
    });
  });

  group('QueueBuilder — per-side exercises (PRD §21)', () {
    test('expands each set into left + right work steps', () {
      final queue = QueueBuilder.build(
        [_ex('Lunges', sets: 2, mode: WorkoutMode.perSide, restSec: 60)],
      );

      final work = queue.whereType<WorkStep>().toList();
      expect(work.length, 4);
      expect(work[0].side, Side.left);
      expect(work[0].setNumber, 1);
      expect(work[1].side, Side.right);
      expect(work[1].setNumber, 1);
      expect(work[2].side, Side.left);
      expect(work[2].setNumber, 2);
      expect(work[3].side, Side.right);
      expect(work[3].setNumber, 2);

      // Rest between sets but not after the last one.
      expect(queue.whereType<RestStep>().length, 1);
      expect(queue.last, isA<CompletedStep>());
    });
  });
}
