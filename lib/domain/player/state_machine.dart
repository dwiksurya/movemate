import 'player_step.dart';

enum PlayerPhase { idle, prep, working, resting, finished }

/// Events emitted on transitions; the controller turns them into
/// persistence (set results) and, in M3, audio/haptic feedback (PRD §26).
enum PlayerEventType {
  prepFinished,
  setCompleted,
  restFinished,
  workoutFinished,
}

class PlayerEvent {
  final PlayerEventType type;
  final WorkStep? workStep;

  const PlayerEvent(this.type, {this.workStep});
}

/// Source of monotonic elapsed time. The machine never reads wall-clock time
/// and never counts timer ticks: progress is always derived from
/// `endsAt - now`, so backgrounding the app cannot drift the timer
/// (PLAN §3.3).
typedef ElapsedSource = Duration Function();

class PlayerSnapshot {
  final PlayerPhase phase;
  final bool paused;
  final int stepIndex;
  final PlayerStep currentStep;
  final Duration remaining;
  final int completedSets;
  final int totalSets;
  final int totalSteps;

  const PlayerSnapshot({
    required this.phase,
    required this.paused,
    required this.stepIndex,
    required this.currentStep,
    required this.remaining,
    required this.completedSets,
    required this.totalSets,
    required this.totalSteps,
  });
}

/// Event-driven state machine over a prebuilt step queue.
///
/// States: idle → prep → working → resting → … → finished, with `paused`
/// attached to any state. Timed steps advance automatically via [tick];
/// rep-based sets advance through [completeSet] (PRD §20).
class PlayerStateMachine {
  final List<PlayerStep> queue;
  final ElapsedSource now;
  final void Function(PlayerEvent event)? onEvent;

  int _index = 0;
  bool _started = false;
  bool _paused = false;
  bool _finished = false;

  /// Absolute expiry of the current timed step, in `now()` space.
  Duration _endsAt = Duration.zero;
  Duration _remainingAtPause = Duration.zero;

  /// Indices of work steps completed by the user or by their timer.
  final Set<int> _completedWorkIndices = {};

  /// Set-start index → every work index belonging to that set. A set counts
  /// as completed only when all its members (both per-side halves) are done.
  late final Map<int, List<int>> _setGroups = _buildSetGroups();
  late final int totalSets = _setGroups.length;

  PlayerStateMachine({
    required this.queue,
    required this.now,
    this.onEvent,
  }) {
    assert(queue.isNotEmpty, 'queue must not be empty');
    assert(queue.last is CompletedStep, 'queue must end with CompletedStep');
  }

  // ---------------------------------------------------------------- state

  PlayerStep get _current => queue[_index];

  PlayerPhase get phase {
    if (!_started || _finished || _current is CompletedStep) {
      return PlayerPhase.finished;
    }
    return switch (_current) {
      PrepStep() => PlayerPhase.prep,
      WorkStep() => PlayerPhase.working,
      RestStep() => PlayerPhase.resting,
      CompletedStep() => PlayerPhase.finished,
    };
  }

  /// Time left in the current timed step; zero for rep-based work steps.
  Duration get remaining {
    if (_current.duration == Duration.zero) return Duration.zero;
    if (_paused) return _remainingAtPause;
    final left = _endsAt - now();
    return left < Duration.zero ? Duration.zero : left;
  }

  int get completedSets => _setGroups.values
      .where((members) => members.every(_completedWorkIndices.contains))
      .length;

  PlayerSnapshot get snapshot => PlayerSnapshot(
        phase: phase,
        paused: _paused,
        stepIndex: _index,
        currentStep: _current,
        remaining: remaining,
        completedSets: completedSets,
        totalSets: totalSets,
        totalSteps: queue.length,
      );

  // ------------------------------------------------------------- lifecycle

  void start() {
    if (_started || _finished) return;
    _started = true;
    _enter(0);
  }

  /// Resumes a persisted position (PLAN §3.4). Work steps before
  /// [stepIndex] count as completed; [remaining] restores a partially
  /// elapsed timed step.
  void restore({required int stepIndex, Duration? remaining}) {
    assert(!_started, 'restore must be called before start');
    _started = true;
    for (var i = 0; i < stepIndex && i < queue.length; i++) {
      if (queue[i] is WorkStep) _completedWorkIndices.add(i);
    }
    _enter(stepIndex.clamp(0, queue.length - 1), remainingOverride: remaining);
  }

  /// Re-evaluates the current step against elapsed time and cascades any
  /// expired steps (e.g. after returning from background).
  void tick() {
    if (!_started || _paused || _finished) return;
    var guard = 0;
    while (guard++ <= queue.length) {
      final step = _current;
      if (step.duration == Duration.zero || now() < _endsAt) return;

      if (step is PrepStep) {
        onEvent?.call(const PlayerEvent(PlayerEventType.prepFinished));
      } else if (step is RestStep) {
        onEvent?.call(const PlayerEvent(PlayerEventType.restFinished));
      }
      _advance(countsAsCompleted: step is WorkStep);
      if (_finished) return;
    }
  }

  // ---------------------------------------------------------------- events

  /// A rep-based set (or per-side half) is done — PRD §20/§21.
  void completeSet() {
    if (!_canAct || _paused) return;
    final step = _current;
    if (step is! WorkStep || step.isTimed) return;
    _advance(countsAsCompleted: true);
  }

  /// Skips the current step; a skipped work step is NOT counted as done.
  void skip() {
    if (!_canAct || _paused) return;
    _advance(countsAsCompleted: false);
  }

  /// Skip Rest (PRD §22).
  void skipRest() {
    if (_current is RestStep) skip();
  }

  void pause() {
    if (!_canAct || _paused) return;
    _paused = true;
    if (_current.duration > Duration.zero) {
      _remainingAtPause = _endsAt - now();
      if (_remainingAtPause < Duration.zero) _remainingAtPause = Duration.zero;
    }
  }

  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_current.duration > Duration.zero) {
      _endsAt = now() + _remainingAtPause;
    }
  }

  /// Redoes the current set from its first work step (per-side: left side).
  /// Available while paused too — PRD §24 shows Restart Set on the pause
  /// screen.
  void restartSet() {
    if (!_canAct) return;
    final (startIdx, endIdx) = _currentSetBounds();
    if (startIdx == null) return;
    for (var i = startIdx; i <= endIdx; i++) {
      _completedWorkIndices.remove(i);
    }
    _enter(startIdx);
  }

  /// Steps back to the previous work step and redoes it (PRD §24 Previous).
  /// At the very beginning it restarts the current step instead.
  void previous() {
    if (!_canAct || _paused) return;
    var i = _index - 1;
    while (i >= 0 && queue[i] is! WorkStep) {
      i--;
    }
    if (i < 0) {
      _enter(_index);
      return;
    }
    _completedWorkIndices.remove(i);
    _enter(i);
  }

  /// Finish early (PRD §24/§47); the session keeps the sets already done.
  /// Also available while paused (PRD §24 pause screen).
  void finishWorkout() {
    if (_finished) return;
    _finished = true;
    onEvent?.call(const PlayerEvent(PlayerEventType.workoutFinished));
  }

  // -------------------------------------------------------------- internal

  bool get _canAct => _started && !_finished;

  /// True while the user paused the workout (PRD §24).
  bool get paused => _paused;

  void _enter(int index, {Duration? remainingOverride}) {
    _index = index;
    final step = queue[index];
    if (step is CompletedStep) {
      _finished = true;
      onEvent?.call(const PlayerEvent(PlayerEventType.workoutFinished));
      return;
    }
    if (step.duration > Duration.zero) {
      final fresh = remainingOverride ?? step.duration;
      _endsAt = now() + fresh;
      // While paused the countdown must stay frozen at the fresh duration
      // (Restart Set from the pause screen re-enters a timed step).
      _remainingAtPause = _paused ? fresh : Duration.zero;
    }
  }

  void _advance({required bool countsAsCompleted}) {
    if (_finished) return;
    final leaving = _current;
    if (leaving is WorkStep && countsAsCompleted) {
      _completedWorkIndices.add(_index);
      onEvent
          ?.call(PlayerEvent(PlayerEventType.setCompleted, workStep: leaving));
    }

    if (_index >= queue.length - 1) {
      _enter(queue.length - 1); // CompletedStep → finishes.
    } else {
      _enter(_index + 1);
    }
  }

  /// Bounds of the set the user is currently "in":
  /// - working → that set;
  /// - prep → the upcoming set of that exercise;
  /// - rest → the set that just finished.
  (int?, int) _currentSetBounds() {
    if (_current is WorkStep) return (_setStart(_index), _index);
    if (_current is PrepStep) {
      for (var j = _index + 1; j < queue.length; j++) {
        if (queue[j] is WorkStep) return (_setStart(j), _setEnd(j));
      }
      return (null, _index);
    }
    if (_current is RestStep) {
      for (var j = _index - 1; j >= 0; j--) {
        if (queue[j] is WorkStep) return (_setStart(j), j);
      }
    }
    return (null, _index);
  }

  /// First index of the set containing work step [idx].
  int _setStart(int idx) {
    final step = queue[idx] as WorkStep;
    var i = idx;
    while (i - 1 >= 0) {
      final prev = queue[i - 1];
      if (prev is WorkStep &&
          prev.exerciseIndex == step.exerciseIndex &&
          prev.setNumber == step.setNumber) {
        i--;
      } else {
        break;
      }
    }
    return i;
  }

  /// Last index of the set containing work step [idx].
  int _setEnd(int idx) {
    final step = queue[idx] as WorkStep;
    var i = idx;
    while (i + 1 < queue.length) {
      final next = queue[i + 1];
      if (next is WorkStep &&
          next.exerciseIndex == step.exerciseIndex &&
          next.setNumber == step.setNumber) {
        i++;
      } else {
        break;
      }
    }
    return i;
  }

  Map<int, List<int>> _buildSetGroups() {
    final groups = <int, List<int>>{};
    var i = 0;
    while (i < queue.length) {
      final step = queue[i];
      if (step is! WorkStep) {
        i++;
        continue;
      }
      final end = _setEnd(i);
      groups[i] = [for (var j = i; j <= end; j++) j];
      i = end + 1;
    }
    return groups;
  }
}
