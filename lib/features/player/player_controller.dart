import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/session_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/model/models.dart';
import '../../domain/player/player_step.dart';
import '../../domain/player/queue_builder.dart';
import '../../domain/player/state_machine.dart';
import 'player_feedback.dart';

/// UI-facing player state; `active == false` means no workout is running.
class PlayerUiState {
  final bool active;
  final String? sessionId;
  final String? workoutName;
  final PlayerSnapshot? snapshot;

  /// Catalog image per exercise index, for the player animation area
  /// (PRD §18). Null for unresolved exercises.
  final List<String?> exerciseImageUrls;

  const PlayerUiState({
    this.active = false,
    this.sessionId,
    this.workoutName,
    this.snapshot,
    this.exerciseImageUrls = const [],
  });

  static const idle = PlayerUiState();
}

/// Summary handed to the Workout Complete screen (PRD §27).
final lastSessionSummaryProvider = StateProvider<SessionSummary?>((ref) => null);

final playerControllerProvider =
    NotifierProvider<PlayerController, PlayerUiState>(PlayerController.new);

/// Bridges the pure [PlayerStateMachine] to repositories: records set
/// results, persists resume snapshots, closes the session on finish
/// (PLAN §3.2/§3.4).
class PlayerController extends Notifier<PlayerUiState> {
  PlayerStateMachine? _machine;
  Timer? _ticker;
  final Stopwatch _clock = Stopwatch();
  String? _sessionId;
  List<String> _exerciseIds = const [];
  int _lastPersistedStep = -1;
  PlayerFeedback? _feedback;

  /// Last (stepIndex, whole second) the countdown beep was emitted for —
  /// guards the 3-2-1 cue against the 250 ms ticker (PRD §22/§26).
  int _lastTickStep = -1;
  int _lastTickSecond = -1;

  /// Optional weight typed for the current rep-based set (PRD §37 weight
  /// tracking); consumed by the next `setCompleted` event.
  double? _pendingWeight;

  /// Last weight used per exercise, so the field pre-fills the next set.
  final Map<int, double> _lastWeights = {};

  /// Pre-fill for the weight field on [exerciseIndex] (null = empty).
  double? lastWeightFor(int exerciseIndex) => _lastWeights[exerciseIndex];

  @override
  PlayerUiState build() {
    ref.onDispose(() {
      _stopTicker();
      _feedback?.dispose();
    });
    return PlayerUiState.idle;
  }

  /// Starts a fresh session of [workoutId] (PRD §18).
  Future<void> startWorkout(String workoutId) async {
    final detail =
        await ref.read(workoutRepositoryProvider).loadWorkout(workoutId);
    if (detail == null || detail.exercises.isEmpty) return;
    final settings = await ref.read(playerSettingsProvider.future);
    await _begin(detail, settings, restore: null);
  }

  /// Continues a persisted session after the app was killed (PRD §47).
  Future<void> resumeActiveSession() async {
    final session = await ref.read(sessionRepositoryProvider).activeSession();
    if (session == null) return;
    final detail =
        await ref.read(workoutRepositoryProvider).loadWorkout(session.workoutId);
    if (detail == null || detail.exercises.isEmpty) return;
    final settings = await ref.read(playerSettingsProvider.future);
    await _begin(detail, settings,
        restore: (
          stepIndex: session.currentStepIndex ?? 0,
          remaining: session.currentStepRemainingMs == null
              ? null
              : Duration(milliseconds: session.currentStepRemainingMs!),
        ));
  }

  // ------------------------------------------------------------- actions

  void completeSet({double? weight}) {
    _pendingWeight = weight;
    _machine?.completeSet();
    _syncState(persist: true);
  }

  void skip() {
    _machine?.skip();
    _syncState(persist: true);
  }

  void skipRest() {
    _machine?.skipRest();
    _syncState(persist: true);
  }

  void pause() {
    _machine?.pause();
    _syncState(persist: true);
  }

  void resume() {
    _machine?.resume();
    _syncState(persist: true);
  }

  void restartSet() {
    _machine?.restartSet();
    _syncState(persist: true);
  }

  void previous() {
    _machine?.previous();
    _syncState(persist: true);
  }

  void finishWorkout() {
    _machine?.finishWorkout();
  }

  /// Clears player state after the summary screen (Done).
  void reset() {
    _stopTicker();
    _machine = null;
    _sessionId = null;
    _lastPersistedStep = -1;
    _pendingWeight = null;
    _lastWeights.clear();
    _feedback?.dispose();
    _feedback = null;
    ref.read(lastSessionSummaryProvider.notifier).state = null;
    state = PlayerUiState.idle;
  }

  // ------------------------------------------------------------ internal

  Future<void> _begin(
    WorkoutWithExercises detail,
    PlayerSettings settings, {
    required ({int stepIndex, Duration? remaining})? restore,
  }) async {
    final queue = QueueBuilder.build(
      detail.exercises,
      config: PlayerConfig(
        prepEnabled: settings.prepEnabled,
        prepSeconds: settings.prepSeconds,
      ),
    );
    _exerciseIds = [for (final e in detail.exercises) e.id];
    _clock
      ..reset()
      ..start();
    _machine = PlayerStateMachine(
      queue: queue,
      now: () => _clock.elapsed,
      onEvent: _handleEvent,
    );
    _lastPersistedStep = -1;
    _lastTickStep = -1;
    _lastTickSecond = -1;
    _pendingWeight = null;
    _lastWeights.clear();
    _feedback?.dispose();
    _feedback = PlayerFeedback(
      soundEnabled: settings.soundEnabled,
      vibrationEnabled: settings.vibrationEnabled,
    );
    final imageUrls = await _exerciseImageUrls(detail.exercises);

    if (restore != null) {
      _sessionId = (await ref.read(sessionRepositoryProvider).activeSession())?.id;
      _machine!.restore(
          stepIndex: restore.stepIndex, remaining: restore.remaining);
    } else {
      final session = await ref
          .read(sessionRepositoryProvider)
          .createSession(workoutId: detail.workout.id);
      _sessionId = session.id;
      _machine!.start();
    }

    _startTicker();
    state = PlayerUiState(
      active: true,
      sessionId: _sessionId,
      workoutName: detail.workout.name,
      snapshot: _machine!.snapshot,
      exerciseImageUrls: imageUrls,
    );
  }

  /// Catalog image per exercise, resolved from the local cache so the player
  /// never touches the network (PRD §46).
  Future<List<String?>> _exerciseImageUrls(List<WorkoutExercise> exercises) async {
    final db = ref.read(appDatabaseProvider);
    final ids = [
      for (final e in exercises)
        if (e.exerciseDbId != null) e.exerciseDbId!,
    ];
    if (ids.isEmpty) return List.filled(exercises.length, null);
    final rows =
        await (db.select(db.exercisesCache)..where((t) => t.id.isIn(ids))).get();
    final byId = {for (final r in rows) r.id: r.imageUrl};
    return [
      for (final e in exercises)
        e.exerciseDbId == null ? null : byId[e.exerciseDbId],
    ];
  }

  void _handleEvent(PlayerEvent event) {
    switch (event.type) {
      case PlayerEventType.setCompleted:
        final ws = event.workStep!;
        final sid = _sessionId;
        final weight = _pendingWeight;
        _pendingWeight = null;
        if (weight != null) _lastWeights[ws.exerciseIndex] = weight;
        if (sid == null || ws.exerciseIndex >= _exerciseIds.length) return;
        unawaited(ref.read(sessionRepositoryProvider).addSetResult(
              sessionId: sid,
              workoutExerciseId: _exerciseIds[ws.exerciseIndex],
              setNumber: ws.setNumber,
              side: ws.side,
              reps: ws.targetReps,
              durationSec: ws.targetDurationSec,
              weight: weight,
            ));
        _announceSetDone();
      case PlayerEventType.prepFinished:
        _feedback?.play(PlayerSound.start);
        _feedback?.vibrate(VibrationStrength.medium);
      case PlayerEventType.restFinished:
        _feedback?.play(PlayerSound.restEnd);
        _feedback?.vibrate(VibrationStrength.medium);
      case PlayerEventType.workoutFinished:
        _feedback?.play(PlayerSound.complete);
        _feedback?.vibrate(VibrationStrength.heavy);
        unawaited(_closeSession());
    }
  }

  /// Plays the set-completed cue once the whole set is finished — for
  /// per-side exercises only after the RIGHT side (PRD §21/§26).
  void _announceSetDone() {
    final machine = _machine;
    if (machine == null) return;
    final queue = machine.queue;
    // The event fires while the completed step is still current.
    final nextIsWork =
        machine.snapshot.stepIndex + 1 < queue.length &&
            queue[machine.snapshot.stepIndex + 1] is WorkStep;
    if (nextIsWork) return; // per-side: left half of the set just ended
    _feedback?.play(PlayerSound.beep);
    _feedback?.vibrate(VibrationStrength.medium);
  }

  Future<void> _closeSession() async {
    final machine = _machine;
    final sid = _sessionId;
    if (machine == null || sid == null) return;
    _stopTicker();

    final finishedEarly = machine.completedSets < machine.totalSets;
    final repo = ref.read(sessionRepositoryProvider);
    await repo.completeSession(
      sessionId: sid,
      durationSec: _clock.elapsed.inSeconds,
      finishedEarly: finishedEarly,
    );
    ref.read(lastSessionSummaryProvider.notifier).state =
        await repo.loadSummary(sid);

    // Final state so the screen can navigate to the summary.
    state = PlayerUiState(
      active: true,
      sessionId: sid,
      workoutName: state.workoutName,
      snapshot: machine.snapshot,
      exerciseImageUrls: state.exerciseImageUrls,
    );
  }

  void _startTicker() {
    _stopTicker();
    // UI refresh cadence only — timer correctness comes from the monotonic
    // clock inside the state machine (PLAN §3.3).
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _machine?.tick();
      _emitCountdownTicks();
      _syncState();
    });
  }

  /// Beeps the last 3 seconds of prep / timed work / rest (PRD §22's
  /// 3-2-1 and PRD §26's countdown feedback).
  void _emitCountdownTicks() {
    final machine = _machine;
    final feedback = _feedback;
    if (machine == null || feedback == null || machine.paused) return;
    final snap = machine.snapshot;
    if (snap.currentStep.duration == Duration.zero) return;
    final sec = snap.remaining.inSeconds;
    if (snap.stepIndex != _lastTickStep) {
      // Entered a new step — remember the starting second without beeping.
      _lastTickStep = snap.stepIndex;
      _lastTickSecond = sec;
      return;
    }
    if (sec != _lastTickSecond && sec >= 1 && sec <= 3) {
      feedback.play(PlayerSound.tick);
      feedback.vibrate(VibrationStrength.tick);
    }
    _lastTickSecond = sec;
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _syncState({bool persist = false}) {
    final machine = _machine;
    if (machine == null || _sessionId == null) return;
    final snap = machine.snapshot;
    state = PlayerUiState(
      active: true,
      sessionId: _sessionId,
      workoutName: state.workoutName,
      snapshot: snap,
      exerciseImageUrls: state.exerciseImageUrls,
    );
    final stepChanged = snap.stepIndex != _lastPersistedStep;
    if ((persist || stepChanged) && _sessionId != null) {
      _lastPersistedStep = snap.stepIndex;
      unawaited(ref.read(sessionRepositoryProvider).saveSnapshot(
            sessionId: _sessionId!,
            stepIndex: snap.stepIndex,
            remainingMs: snap.remaining.inMilliseconds,
          ));
    }
  }
}
