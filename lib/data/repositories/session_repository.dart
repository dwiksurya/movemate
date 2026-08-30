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

/// One row of the history list (PRD §29).
class HistoryEntry {
  final String sessionId;
  final String workoutName;
  final DateTime startedAt;
  final int durationSec;
  final bool finishedEarly;
  final int exercisesCount;
  final int setsCount;
  final int? rating;

  const HistoryEntry({
    required this.sessionId,
    required this.workoutName,
    required this.startedAt,
    required this.durationSec,
    required this.finishedEarly,
    required this.exercisesCount,
    required this.setsCount,
    this.rating,
  });
}

/// One completed set line on the session detail screen (PRD §29).
class SetLine {
  final int setNumber;
  final Side side;
  final int? reps;
  final int? durationSec;
  final double? weight;

  const SetLine({
    required this.setNumber,
    required this.side,
    this.reps,
    this.durationSec,
    this.weight,
  });
}

/// One exercise block of the session detail screen.
class SessionExerciseDetail {
  final String name;
  final List<SetLine> sets;

  const SessionExerciseDetail({required this.name, required this.sets});
}

/// A stored session with everything the detail screen renders (PRD §29).
class SessionDetail {
  final String sessionId;
  final String workoutName;
  final DateTime startedAt;
  final int durationSec;
  final bool finishedEarly;
  final int? rating;
  final String? notes;
  final List<SessionExerciseDetail> exercises;

  const SessionDetail({
    required this.sessionId,
    required this.workoutName,
    required this.startedAt,
    required this.durationSec,
    required this.finishedEarly,
    this.rating,
    this.notes,
    required this.exercises,
  });
}

/// Basic progress numbers for the Profile screen (PRD §37).
class SessionStats {
  final int thisWeek;
  final int thisMonth;
  final int total;

  const SessionStats({
    required this.thisWeek,
    required this.thisMonth,
    required this.total,
  });

  static const zero = SessionStats(thisWeek: 0, thisMonth: 0, total: 0);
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
    double? weight,
  }) async {
    await db.into(db.setResults).insert(SetResultsCompanion.insert(
          id: _uuid.v4(),
          sessionId: sessionId,
          workoutExerciseId: workoutExerciseId,
          setNumber: setNumber,
          side: side,
          reps: Value(reps),
          durationSec: Value(durationSec),
          weight: Value(weight),
          completed: true,
        ));
  }

  /// Rating + notes entered on the Workout Complete screen (PRD §28).
  Future<void> updateSessionFeedback({
    required String sessionId,
    int? rating,
    String? notes,
  }) async {
    await (db.update(db.sessions)..where((t) => t.id.equals(sessionId)))
        .write(SessionsCompanion(
      rating: Value(rating),
      notes: Value(notes),
    ));
  }

  // ------------------------------------------------------- history (M4)

  /// Closed sessions (history/progress never counts an `active` run —
  /// PLAN §4.1), newest first.
  static Expression<bool> _closedStatus(
          GeneratedColumnWithTypeConverter<SessionStatus, int> status) =>
      status.equalsValue(SessionStatus.completed) |
      status.equalsValue(SessionStatus.finishedEarly);

  /// History list (PRD §29), aggregated per session. Re-emits whenever
  /// sessions or workouts change; set results only change while a session is
  /// active (not in history), so that is enough.
  Stream<List<HistoryEntry>> watchHistoryEntries({int limit = 60}) async* {
    final query = db.select(db.sessions).join([
      innerJoin(db.workouts, db.workouts.id.equalsExp(db.sessions.workoutId)),
    ])
      ..where(_closedStatus(db.sessions.status))
      ..orderBy([OrderingTerm.desc(db.sessions.startedAt)])
      ..limit(limit);

    await for (final rows in query.watch()) {
      if (rows.isEmpty) {
        yield const [];
        continue;
      }
      final sessions = rows.map((r) => r.readTable(db.sessions)).toList();
      final names = {
        for (final r in rows) r.readTable(db.sessions).id: r.readTable(db.workouts).name,
      };
      final counts = await _countsForSessions(sessions.map((s) => s.id).toList());
      yield [
        for (final s in sessions)
          HistoryEntry(
            sessionId: s.id,
            workoutName: names[s.id] ?? 'Workout',
            startedAt: s.startedAt,
            durationSec: s.durationSec ?? 0,
            finishedEarly: s.status == SessionStatus.finishedEarly,
            exercisesCount: counts.exercises[s.id]?.length ?? 0,
            setsCount: counts.sets[s.id]?.length ?? 0,
            rating: s.rating,
          ),
      ];
    }
  }

  /// Completed sessions since local midnight [start], ascending. Used for the
  /// weekly progress strip (PLAN §4.1: per tanggal lokal).
  Stream<List<SessionRow>> watchClosedSince(DateTime start) {
    return (db.select(db.sessions)
          ..where((t) =>
              _closedStatus(t.status) &
              t.completedAt.isBiggerOrEqualValue(start))
          ..orderBy([(t) => OrderingTerm.asc(t.completedAt)]))
        .watch();
  }

  /// One-shot fetch of closed sessions since [start] (ascending).
  Future<List<SessionRow>> closedSince(DateTime start) {
    return (db.select(db.sessions)
          ..where((t) =>
              _closedStatus(t.status) &
              t.completedAt.isBiggerOrEqualValue(start))
          ..orderBy([(t) => OrderingTerm.asc(t.completedAt)]))
        .get();
  }

  /// Workouts this week / this month / total (PRD §37), counted from
  /// `completedAt` on local calendar boundaries.
  Stream<SessionStats> watchStats({
    required DateTime weekStart,
    required DateTime monthStart,
  }) {
    return (db.select(db.sessions)..where((t) => _closedStatus(t.status)))
        .watch()
        .map((rows) {
      var week = 0, month = 0;
      for (final s in rows) {
        final at = s.completedAt;
        if (at == null) continue;
        if (!at.isBefore(weekStart)) week++;
        if (!at.isBefore(monthStart)) month++;
      }
      return SessionStats(thisWeek: week, thisMonth: month, total: rows.length);
    });
  }

  /// Everything the session detail screen renders (PRD §29): per exercise,
  /// the recorded sets in order, sides and weights included.
  Future<SessionDetail?> loadSessionDetail(String sessionId) async {
    final s = await (db.select(db.sessions)
          ..where((t) => t.id.equals(sessionId)))
        .getSingleOrNull();
    if (s == null) return null;
    final w = await (db.select(db.workouts)
          ..where((t) => t.id.equals(s.workoutId)))
        .getSingleOrNull();

    final results = await (db.select(db.setResults).join([
      leftOuterJoin(db.workoutExercises,
          db.workoutExercises.id.equalsExp(db.setResults.workoutExerciseId)),
    ])
          ..where(db.setResults.sessionId.equals(sessionId) &
              db.setResults.completed.equals(true))
          ..orderBy([
            OrderingTerm.asc(db.workoutExercises.sortOrder),
            OrderingTerm.asc(db.setResults.setNumber),
          ]))
        .get();

    // Group the flat set rows by exercise, keeping sort order.
    final exercises = <SessionExerciseDetail>[];
    final indexByName = <String, int>{};
    for (final row in results) {
      final r = row.readTable(db.setResults);
      final we = row.readTableOrNull(db.workoutExercises);
      final name = we?.name ?? 'Exercise';
      final key = r.workoutExerciseId;
      final idx = indexByName.putIfAbsent(key, () {
        exercises.add(SessionExerciseDetail(name: name, sets: const []));
        return exercises.length - 1;
      });
      final block = exercises[idx];
      exercises[idx] = SessionExerciseDetail(
        name: block.name,
        sets: [
          ...block.sets,
          SetLine(
            setNumber: r.setNumber,
            side: r.side,
            reps: r.reps,
            durationSec: r.durationSec,
            weight: r.weight,
          ),
        ],
      );
    }

    return SessionDetail(
      sessionId: s.id,
      workoutName: w?.name ?? 'Workout',
      startedAt: s.startedAt,
      durationSec: s.durationSec ?? 0,
      finishedEarly: s.status == SessionStatus.finishedEarly,
      rating: s.rating,
      notes: s.notes,
      exercises: exercises,
    );
  }

  Future<({Map<String, Set<String>> exercises, Map<String, Set<String>> sets})
      > _countsForSessions(List<String> sessionIds) async {
    final rows = await (db.select(db.setResults)
          ..where((t) =>
              t.sessionId.isIn(sessionIds.toList()) & t.completed.equals(true)))
        .get();
    final exercises = <String, Set<String>>{};
    final sets = <String, Set<String>>{};
    for (final r in rows) {
      exercises.putIfAbsent(r.sessionId, () => {}).add(r.workoutExerciseId);
      sets.putIfAbsent(r.sessionId, () => {})
          .add('${r.workoutExerciseId}#${r.setNumber}');
    }
    return (exercises: exercises, sets: sets);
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
