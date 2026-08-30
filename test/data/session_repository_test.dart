import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/db/database.dart';
import 'package:movemate/data/repositories/session_repository.dart';
import 'package:movemate/domain/model/models.dart';
import 'package:movemate/shared/utils/dates.dart';

void main() {
  late AppDatabase db;
  late SessionRepository repo;
  var seq = 0;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = SessionRepository(db);
    seq = 0;
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> seedWorkout({
    String name = 'Full Body A',
    List<WorkoutExercise> exercises = const [],
  }) async {
    final workoutId = 'w-1';
    await db.into(db.workouts).insert(WorkoutsCompanion.insert(
          id: workoutId,
          name: name,
        ));
    for (final e in exercises) {
      await db.into(db.workoutExercises).insert(WorkoutExercisesCompanion(
            id: Value(e.id),
            workoutId: Value(workoutId),
            exerciseDbId: Value(e.exerciseDbId),
            name: Value(e.name),
            sortOrder: Value(e.sortOrder),
            sets: Value(e.sets),
            mode: Value(e.mode),
            reps: Value(e.reps),
            durationSec: Value(e.durationSec),
            restSec: Value(e.restSec),
          ));
    }
    return workoutId;
  }

  Future<String> seedSession(
    String workoutId, {
    SessionStatus status = SessionStatus.completed,
    DateTime? startedAt,
    DateTime? completedAt,
    int? rating,
    String? notes,
  }) async {
    final id = 's-${seq++}';
    await db.into(db.sessions).insert(SessionsCompanion(
          id: Value(id),
          workoutId: Value(workoutId),
          startedAt: Value(startedAt ?? DateTime.now()),
          completedAt: Value(completedAt),
          durationSec: const Value(2040),
          status: Value(status),
          rating: Value(rating),
          notes: Value(notes),
        ));
    return id;
  }

  Future<void> seedSetResult(
    String sessionId,
    String workoutExerciseId, {
    required int setNumber,
    Side side = Side.none,
    int? reps,
    int? durationSec,
    double? weight,
  }) async {
    await db.into(db.setResults).insert(SetResultsCompanion(
          id: Value('r-${seq++}'),
          sessionId: Value(sessionId),
          workoutExerciseId: Value(workoutExerciseId),
          setNumber: Value(setNumber),
          side: Value(side),
          reps: Value(reps),
          durationSec: Value(durationSec),
          weight: Value(weight),
          completed: const Value(true),
        ));
  }

  group('set result weight (PRD §28 weight tracking)', () {
    test('addSetResult stores the optional weight', () async {
      final workoutId = await seedWorkout();
      final sessionId = await seedSession(workoutId);

      await repo.addSetResult(
        sessionId: sessionId,
        workoutExerciseId: 'we-1',
        setNumber: 1,
        side: Side.none,
        reps: 10,
        durationSec: null,
        weight: 12.5,
      );
      await repo.addSetResult(
        sessionId: sessionId,
        workoutExerciseId: 'we-1',
        setNumber: 2,
        side: Side.none,
        reps: 10,
        durationSec: null,
      );

      final rows = await db.select(db.setResults).get();
      expect(rows, hasLength(2));
      expect(rows[0].weight, 12.5);
      expect(rows[1].weight, isNull);
    });
  });

  group('updateSessionFeedback (PRD §28 rating + notes)', () {
    test('persists rating and notes on the session', () async {
      final workoutId = await seedWorkout();
      final sessionId = await seedSession(workoutId, status: SessionStatus.completed);

      await repo.updateSessionFeedback(
        sessionId: sessionId,
        rating: 4,
        notes: 'Felt strong today.',
      );

      final row = await (db.select(db.sessions)
            ..where((t) => t.id.equals(sessionId)))
          .getSingle();
      expect(row.rating, 4);
      expect(row.notes, 'Felt strong today.');
    });
  });

  group('watchHistoryEntries (PRD §29)', () {
    test('lists closed sessions newest first with counts; skips active',
        () async {
      final workoutId = await seedWorkout(name: 'Full Body A');
      final now = DateTime.now();
      final older = await seedSession(workoutId,
          status: SessionStatus.completed, startedAt: now, completedAt: now);
      final newer = await seedSession(workoutId,
          status: SessionStatus.finishedEarly,
          startedAt: now.add(const Duration(hours: 2)),
          completedAt: now.add(const Duration(hours: 2)));
      await seedSession(workoutId,
          status: SessionStatus.active, startedAt: now);

      // Exercise 1: two per-side rows sharing one set number = 1 set.
      await seedSetResult(older, 'we-1',
          setNumber: 1, side: Side.left, reps: 10);
      await seedSetResult(older, 'we-1',
          setNumber: 1, side: Side.right, reps: 10);
      await seedSetResult(older, 'we-1',
          setNumber: 2, side: Side.left, reps: 10);
      await seedSetResult(older, 'we-1',
          setNumber: 2, side: Side.right, reps: 10);
      await seedSetResult(newer, 'we-1', setNumber: 1, reps: 12);
      await seedSetResult(newer, 'we-1', setNumber: 2, reps: 12, weight: 20);

      final entries = await repo.watchHistoryEntries().first;

      expect(entries, hasLength(2)); // active session not in history
      expect(entries[0].sessionId, newer);
      expect(entries[1].sessionId, older);
      expect(entries[0].exercisesCount, 1);
      expect(entries[0].setsCount, 2);
      expect(entries[0].finishedEarly, isTrue);
      expect(entries[1].setsCount, 2); // per-side halves merged
      expect(entries[1].exercisesCount, 1);
    });

    test('is empty with no closed sessions', () async {
      expect(await repo.watchHistoryEntries().first, isEmpty);
    });
  });

  group('watchClosedSince / weekly progress (local dates)', () {
    test('returns completed sessions since local week start', () async {
      final workoutId = await seedWorkout();
      final now = DateTime.now();
      final weekStart = localWeekStart(now);

      await seedSession(workoutId,
          completedAt: weekStart.subtract(const Duration(days: 1)));
      final atWeekStart = await seedSession(workoutId, completedAt: weekStart);
      final today = await seedSession(workoutId, completedAt: now);

      final sessions = await repo.closedSince(weekStart);
      expect(sessions.map((s) => s.id), unorderedEquals([atWeekStart, today]));

      // Weekday mapping for the strip comes from the local calendar.
      expect(sessions.every((s) => s.completedAt!.weekday == now.weekday ||
          s.completedAt!.weekday == weekStart.weekday), isTrue);
    });

    test('watch re-emits after a new session closes', () async {
      final workoutId = await seedWorkout();
      final now = DateTime.now();
      await seedSession(workoutId, completedAt: now);

      expect(await repo.watchClosedSince(localWeekStart(now)).first,
          hasLength(1));
    });
  });

  group('watchStats (PRD §37)', () {
    test('counts this week / this month / total on local boundaries',
        () async {
      final workoutId = await seedWorkout();
      final now = DateTime.now();
      final weekStart = localWeekStart(now);
      final monthStart = localMonthStart(now);

      await seedSession(workoutId, completedAt: now); // week + month
      await seedSession(workoutId,
          completedAt: weekStart.isAfter(monthStart)
              ? weekStart
              : monthStart); // week + month
      await seedSession(workoutId,
          completedAt: weekStart.isBefore(monthStart)
              ? weekStart.subtract(const Duration(days: 1))
              : monthStart.subtract(const Duration(days: 1))); // total only

      final stats = await repo.watchStats(
        weekStart: weekStart,
        monthStart: monthStart,
      ).first;

      expect(stats.total, 3);
      expect(stats.thisWeek, 2);
      expect(stats.thisMonth, 2);
    });

    test('ignores active sessions', () async {
      final workoutId = await seedWorkout();
      await seedSession(workoutId, status: SessionStatus.active);

      final stats = await repo.watchStats(
        weekStart: localWeekStart(DateTime.now()),
        monthStart: localMonthStart(DateTime.now()),
      ).first;

      expect(stats.thisWeek, 0);
      expect(stats.thisMonth, 0);
      expect(stats.total, 0);
    });
  });

  group('loadSessionDetail (PRD §29)', () {
    test('renders exercises in order with sets, sides and weights', () async {
      await seedWorkout(name: 'Full Body A', exercises: [
        const WorkoutExercise(
          id: 'we-1',
          workoutId: 'w-1',
          exerciseDbId: null,
          name: 'Squat',
          sortOrder: 0,
          sets: 2,
          mode: WorkoutMode.reps,
          reps: 10,
          durationSec: null,
          restSec: 60,
          unresolved: false,
        ),
        const WorkoutExercise(
          id: 'we-2',
          workoutId: 'w-1',
          exerciseDbId: null,
          name: 'Lunge',
          sortOrder: 1,
          sets: 1,
          mode: WorkoutMode.perSide,
          reps: 12,
          durationSec: null,
          restSec: 60,
          unresolved: false,
        ),
      ]);
      final sessionId = await seedSession(
        'w-1',
        startedAt: DateTime(2026, 8, 19, 7),
        rating: 5,
        notes: 'Felt strong.',
      );
      await seedSetResult(sessionId, 'we-1',
          setNumber: 1, reps: 10, weight: 10);
      await seedSetResult(sessionId, 'we-1',
          setNumber: 2, reps: 10, weight: 12.5);
      await seedSetResult(sessionId, 'we-2',
          setNumber: 1, side: Side.left, reps: 12);
      await seedSetResult(sessionId, 'we-2',
          setNumber: 1, side: Side.right, reps: 10);

      final detail = await repo.loadSessionDetail(sessionId);

      expect(detail, isNotNull);
      expect(detail!.workoutName, 'Full Body A');
      expect(detail.rating, 5);
      expect(detail.notes, 'Felt strong.');
      expect(detail.exercises.map((e) => e.name).toList(), ['Squat', 'Lunge']);
      final squat = detail.exercises[0].sets;
      expect(squat, hasLength(2));
      expect(squat[0].weight, 10);
      expect(squat[1].weight, 12.5);
      final lunge = detail.exercises[1].sets;
      expect(lunge, hasLength(2)); // both sides recorded
      expect(lunge[0].side, Side.left);
      expect(lunge[1].side, Side.right);
    });

    test('returns null for an unknown session', () async {
      expect(await repo.loadSessionDetail('nope'), isNull);
    });
  });
}
