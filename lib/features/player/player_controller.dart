import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/session_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/player/queue_builder.dart';
import '../../domain/player/state_machine.dart';

/// UI-facing player state; `active == false` means no workout is running.
class PlayerUiState {
  final bool active;
  final String? sessionId;
  final String? workoutName;
  final PlayerSnapshot? snapshot;

  const PlayerUiState({
    this.active = false,
    this.sessionId,
    this.workoutName,
    this.snapshot,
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

  @override
  PlayerUiState build() {
    ref.onDispose(_stopTicker);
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

  void completeSet() {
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
    );
  }

  void _handleEvent(PlayerEvent event) {
    switch (event.type) {
      case PlayerEventType.setCompleted:
        final ws = event.workStep!;
        final sid = _sessionId;
        if (sid == null || ws.exerciseIndex >= _exerciseIds.length) return;
        unawaited(ref.read(sessionRepositoryProvider).addSetResult(
              sessionId: sid,
              workoutExerciseId: _exerciseIds[ws.exerciseIndex],
              setNumber: ws.setNumber,
              side: ws.side,
              reps: ws.targetReps,
              durationSec: ws.targetDurationSec,
            ));
      case PlayerEventType.workoutFinished:
        unawaited(_closeSession());
      case PlayerEventType.prepFinished:
      case PlayerEventType.restFinished:
        break;
    }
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
    );
  }

  void _startTicker() {
    _stopTicker();
    // UI refresh cadence only — timer correctness comes from the monotonic
    // clock inside the state machine (PLAN §3.3).
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _machine?.tick();
      _syncState();
    });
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
