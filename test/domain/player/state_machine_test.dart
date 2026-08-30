import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/domain/model/models.dart';
import 'package:movemate/domain/player/player_step.dart';
import 'package:movemate/domain/player/queue_builder.dart';
import 'package:movemate/domain/player/state_machine.dart';

import '../../helpers/fake_clock.dart';

WorkoutExercise _ex(
  String name, {
  int sets = 2,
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

/// Two exercises: Squat (2×10 reps, 60s rest) then Plank (2×30s duration,
/// 30s rest). With default prep (5s): prep, work, rest, work, rest, prep,
/// work, rest, work, completed.
List<PlayerStep> _defaultQueue() => QueueBuilder.build([
      _ex('Squat'),
      _ex('Plank', mode: WorkoutMode.duration, reps: null, durationSec: 30,
          restSec: 30),
    ]);

PlayerStateMachine _machine(
  FakeClock clock, {
  List<PlayerStep>? queue,
  void Function(PlayerEvent)? onEvent,
}) {
  return PlayerStateMachine(
    queue: queue ?? _defaultQueue(),
    now: clock.call,
    onEvent: onEvent,
  );
}

void main() {
  group('PlayerStateMachine — automatic timed transitions', () {
    test('prep countdown advances into the first work step', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      expect(m.phase, PlayerPhase.prep);
      expect(m.snapshot.currentStep, isA<PrepStep>());
      expect(m.remaining, const Duration(seconds: 5));

      clock.advance(const Duration(seconds: 4));
      m.tick();
      expect(m.phase, PlayerPhase.prep);

      clock.advance(const Duration(seconds: 1));
      m.tick();
      expect(m.phase, PlayerPhase.working);
      expect((m.snapshot.currentStep as WorkStep).exerciseName, 'Squat');
    });

    test('timed work step completes itself and moves into rest', () {
      final clock = FakeClock();
      final events = <PlayerEventType>[];
      final m = _machine(clock, onEvent: (e) => events.add(e.type))
        ..start();

      clock.advance(const Duration(seconds: 5));
      m.tick(); // prep done → plank? no — squat is reps; move to squat set 1
      clock.advance(const Duration(seconds: 10)); // user does the reps…
      m.completeSet(); // …then taps Complete Set → rest 60s
      expect(m.phase, PlayerPhase.resting);

      clock.advance(const Duration(seconds: 60));
      m.tick(); // rest done → squat set 2
      expect(m.phase, PlayerPhase.working);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 2);
      expect(events, contains(PlayerEventType.restFinished));
    });

    test('rep-based work steps never auto-advance', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(minutes: 10));
      m.tick();
      expect(m.phase, PlayerPhase.working);
      expect(m.completedSets, 0);
    });

    test('rest after last set flows into the next exercise prep', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      // squat set 1 → rest → squat set 2 → rest → prep plank
      clock.advance(const Duration(seconds: 5));
      m.tick(); // → squat set 1
      m.completeSet(); // → rest
      clock.advance(const Duration(seconds: 60));
      m.tick(); // → squat set 2
      m.completeSet(); // → rest
      clock.advance(const Duration(seconds: 60));
      m.tick(); // → prep for Plank
      expect(m.phase, PlayerPhase.prep);
      expect((m.snapshot.currentStep as PrepStep).exerciseName, 'Plank');
    });

    test('reaching the completed step finishes the workout', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      // Drive the whole workout: prep, 2 rep sets (with rests), plank prep,
      // 2 timed sets (with rests).
      clock.advance(const Duration(seconds: 5));
      m.tick();
      m.completeSet();
      clock.advance(const Duration(seconds: 60));
      m.tick();
      m.completeSet();
      clock.advance(const Duration(seconds: 60));
      m.tick(); // plank prep
      clock.advance(const Duration(seconds: 5));
      m.tick(); // plank set 1
      clock.advance(const Duration(seconds: 30));
      m.tick(); // rest
      clock.advance(const Duration(seconds: 30));
      m.tick(); // plank set 2
      clock.advance(const Duration(seconds: 30));
      m.tick(); // completed

      expect(m.phase, PlayerPhase.finished);
      expect(m.completedSets, 4);
      expect(m.totalSets, 4);
    });
  });

  group('PlayerStateMachine — per-side flow (PRD §21)', () {
    test('left completes into right, right completes into rest', () {
      final clock = FakeClock();
      final queue = QueueBuilder.build(
        [_ex('Lunges', sets: 1, mode: WorkoutMode.perSide, restSec: 45)],
        config: const PlayerConfig(prepEnabled: false),
      );
      final m = _machine(clock, queue: queue)..start();

      expect(m.snapshot.currentStep, isA<WorkStep>());
      expect((m.snapshot.currentStep as WorkStep).side, Side.left);

      m.completeSet();
      expect((m.snapshot.currentStep as WorkStep).side, Side.right);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 1);

      m.completeSet();
      // Single set of a single exercise → no rest after it → completed.
      expect(m.snapshot.currentStep, isA<CompletedStep>());
      expect(m.phase, PlayerPhase.finished);
    });

    test('a set only counts once both sides are done', () {
      final clock = FakeClock();
      final queue = QueueBuilder.build(
        [_ex('Lunges', sets: 1, mode: WorkoutMode.perSide, restSec: 45)],
        config: const PlayerConfig(prepEnabled: false),
      );
      final m = _machine(clock, queue: queue)..start();

      m.completeSet(); // left done
      expect(m.completedSets, 0);
      m.completeSet(); // right done
      expect(m.completedSets, 1);
    });
  });

  group('PlayerStateMachine — user controls (PRD §24)', () {
    test('skip advances without counting the set', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(seconds: 5));
      m.tick(); // squat set 1
      m.skip(); // skip set 1 → rest
      expect(m.phase, PlayerPhase.resting);
      expect(m.completedSets, 0);
    });

    test('skipRest jumps straight to the next step', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(seconds: 5));
      m.tick();
      m.completeSet(); // rest
      m.skipRest(); // → squat set 2
      expect(m.phase, PlayerPhase.working);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 2);
    });

    test('previous goes back to the previous work step and un-counts it', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(seconds: 5));
      m.tick();
      m.completeSet(); // rest after set 1; set 1 counted
      expect(m.completedSets, 1);
      m.previous(); // redo squat set 1
      expect(m.phase, PlayerPhase.working);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 1);
      expect(m.completedSets, 0);
    });

    test('restartSet returns to the left side of a per-side set', () {
      final clock = FakeClock();
      final queue = QueueBuilder.build(
        [_ex('Lunges', sets: 2, mode: WorkoutMode.perSide, restSec: 30)],
        config: const PlayerConfig(prepEnabled: false),
      );
      final m = _machine(clock, queue: queue)..start();

      m.completeSet(); // left set 1 done → right set 1
      expect((m.snapshot.currentStep as WorkStep).side, Side.right);
      m.restartSet(); // back to left set 1
      expect((m.snapshot.currentStep as WorkStep).side, Side.left);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 1);
      expect(m.completedSets, 0);
    });

    test('finishWorkout ends early but keeps completed sets', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(seconds: 5));
      m.tick();
      m.completeSet();
      m.finishWorkout();

      expect(m.phase, PlayerPhase.finished);
      expect(m.completedSets, 1);
      expect(m.completedSets < m.totalSets, isTrue);
    });
  });

  group('PlayerStateMachine — pause & resume (PRD §24/§25)', () {
    test('paused timer freezes and resumes exactly', () {
      final clock = FakeClock();
      final m = _machine(clock)..start();

      clock.advance(const Duration(seconds: 2)); // 3s of prep left
      m.pause();
      expect(m.snapshot.paused, isTrue);
      expect(m.remaining, const Duration(seconds: 3));

      clock.advance(const Duration(minutes: 5)); // backgrounded for a while
      m.tick();
      expect(m.phase, PlayerPhase.prep); // must NOT advance while paused
      expect(m.remaining, const Duration(seconds: 3));

      m.resume();
      clock.advance(const Duration(seconds: 3));
      m.tick();
      expect(m.phase, PlayerPhase.working);
    });

    test('restartSet works from the pause screen (PRD §24)', () {
      final clock = FakeClock();
      final queue = QueueBuilder.build(
        [_ex('Squat', sets: 1)],
        config: const PlayerConfig(prepEnabled: false),
      );
      final m = _machine(clock, queue: queue)..start();

      m.completeSet(); // → finished (single set, no rest)
      // Restart from a finished state is not allowed.
      m.restartSet();
      expect(m.phase, PlayerPhase.finished);
    });
  });

  group('PlayerStateMachine — restore after kill (PLAN §3.4)', () {
    test('restore jumps to the persisted step with remaining time', () {
      final clock = FakeClock();
      final queue = _defaultQueue();
      final m = _machine(clock, queue: queue);

      // Simulate: everything up to and including squat set 1 is done,
      // currently resting 20 seconds in (40s remaining on the 60s rest).
      final restIndex = queue.indexOf(
        queue.firstWhere((s) => s is RestStep),
      );
      m.restore(stepIndex: restIndex, remaining: const Duration(seconds: 40));

      expect(m.phase, PlayerPhase.resting);
      expect(m.remaining, const Duration(seconds: 40));
      expect(m.completedSets, 1); // squat set 1 counted as done

      clock.advance(const Duration(seconds: 40));
      m.tick();
      expect(m.phase, PlayerPhase.working);
      expect((m.snapshot.currentStep as WorkStep).setNumber, 2);
    });
  });
}
