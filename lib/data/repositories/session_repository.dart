import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/model/models.dart';
import '../db/database.dart';

/// Aggregated result shown on the Workout Complete screen (PRD §27).
class SessionSummary {
  final String sessionId;
  final String workoutName;
  final int durationSec;
  final int exercisesCount;
  final int completedSets;
  final int totalSets;
  final bool finishedEarly;

  const SessionSummary({
    required this.sessionId,
    required this.workoutName,
    required this.durationSec,
    required this.exercisesCount,
    required this.completedSets,
    required this.totalSets,
    required this.finishedEarly,
  });
}

class SessionRepository {
  final AppDatabase db;

  SessionRepository(this.db);

  static const _uuid = Uuid();

  /// Starts a new session; any stale `active` session is closed first so at
  /// most one session can be running.
  Future<SessionRow> createSession({required String workoutId}) async {
    await (db.update(db.sessions)
          ..where((t) => t.status.equalsValue(SessionStatus.active)))
        .write(SessionsCompanion(
          status: const Value(SessionStatus.finishedEarly),
          completedAt: Value(DateTime.now()),
        ));

    final id = _uuid.v4();
    await db.into(db.sessions).insert(SessionsCompanion.insert(
          id: id,
          workoutId: workoutId,
          startedAt: DateTime.now(),
          status: SessionStatus.active,
        ));
    return (db.select(db.sessions)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Persists the player position so a killed app can resume (PLAN §3.4).
  Future<void> saveSnapshot({
    required String sessionId,
    required int stepIndex,
    required int remainingMs,
  }) async {
    await (db.update(db.sessions)..where((t) => t.id.equals(sessionId)))
        .write(SessionsCompanion(
      currentStepIndex: Value(stepIndex),
      currentStepRemainingMs: Value(remainingMs),
    ));
  }

  Future<void> completeSession({
    required String sessionId,
    required int durationSec,
    required bool finishedEarly,
  }) async {
    await (db.update(db.sessions)..where((t) => t.id.equals(sessionId)))
        .write(SessionsCompanion(
      completedAt: Value(DateTime.now()),
      durationSec: Value(durationSec),
      status: Value(finishedEarly
          ? SessionStatus.finishedEarly
          : SessionStatus.completed),
      // Snapshot no longer needed once the session is closed.
      currentStepIndex: const Value(null),
      currentStepRemainingMs: const Value(null),
    ));
  }

  Future<SessionRow?> activeSession() =>
      (db.select(db.sessions)
            ..where((t) => t.status.equalsValue(SessionStatus.active))
            ..limit(1))
          .getSingleOrNull();

  Stream<SessionRow?> watchActiveSession() =>
      (db.select(db.sessions)
            ..where((t) => t.status.equalsValue(SessionStatus.active))
            ..limit(1))
          .watchSingleOrNull();

  Future<void> addSetResult({
    required String sessionId,
    required String workoutExerciseId,
    required int setNumber,
    required Side side,
    required int? reps,
    required int? durationSec,
  }) async {
    await db.into(db.setResults).insert(SetResultsCompanion.insert(
          id: _uuid.v4(),
          sessionId: sessionId,
          workoutExerciseId: workoutExerciseId,
          setNumber: setNumber,
          side: side,
          reps: Value(reps),
          durationSec: Value(durationSec),
          completed: true,
        ));
  }

  Future<SessionSummary?> loadSummary(String sessionId) async {
    final s = await (db.select(db.sessions)
          ..where((t) => t.id.equals(sessionId)))
        .getSingleOrNull();
    if (s == null) return null;

    final w = await (db.select(db.workouts)
          ..where((t) => t.id.equals(s.workoutId)))
        .getSingleOrNull();
    final exRows = await (db.select(db.workoutExercises)
          ..where((t) => t.workoutId.equals(s.workoutId)))
        .get();
    final results = await (db.select(db.setResults)
          ..where((t) =>
              t.sessionId.equals(sessionId) & t.completed.equals(true)))
        .get();

    // Distinct (exercise, set) pairs; per-side halves share one pair, so a
    // half-finished per-side set still counts as done (acceptable for M0).
    final completedSets = results
        .map((r) => '${r.workoutExerciseId}#${r.setNumber}')
        .toSet()
        .length;

    return SessionSummary(
      sessionId: s.id,
      workoutName: w?.name ?? 'Workout',
      durationSec: s.durationSec ?? 0,
      exercisesCount:
          results.map((r) => r.workoutExerciseId).toSet().length,
      completedSets: completedSets,
      totalSets: exRows.fold<int>(0, (sum, e) => sum + e.sets),
      finishedEarly: s.status == SessionStatus.finishedEarly,
    );
  }
}
