import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/session_repository.dart';
import '../../shared/utils/dates.dart';

/// History list, newest first (PRD §29).
final historyEntriesProvider =
    StreamProvider.autoDispose<List<HistoryEntry>>((ref) {
  return ref.watch(sessionRepositoryProvider).watchHistoryEntries();
});

/// Weekly progress strip data (PRD §6): which local weekdays of the current
/// week have a completed session, vs. which days have a workout scheduled.
class WeeklyProgress {
  final Set<int> scheduledWeekdays;
  final Set<int> completedWeekdays;

  const WeeklyProgress({
    required this.scheduledWeekdays,
    required this.completedWeekdays,
  });

  /// Completed days counted only where a workout was scheduled (the PRD's
  /// "3 / 3 workouts" denominator is the schedule).
  int get completedOfScheduled =>
      scheduledWeekdays.intersection(completedWeekdays).length;
  int get scheduledCount => scheduledWeekdays.length;
}

/// Re-subscribes the completed-sessions watch whenever the schedule changes,
/// so both schedule edits and workout completions refresh the strip.
final weeklyProgressProvider =
    StreamProvider.autoDispose<WeeklyProgress>((ref) async* {
  await ref.watch(seedProvider.future);
  final workoutRepo = ref.watch(workoutRepositoryProvider);
  final sessionRepo = ref.watch(sessionRepositoryProvider);
  final weekStart = localWeekStart(DateTime.now());

  await for (final schedule in workoutRepo.watchSchedule()) {
    final scheduled = schedule.map((e) => e.weekday).toSet();
    yield* sessionRepo.watchClosedSince(weekStart).map((sessions) {
      final days = <int>{
        for (final s in sessions)
          if (s.completedAt != null) s.completedAt!.weekday,
      };
      return WeeklyProgress(
        scheduledWeekdays: scheduled,
        completedWeekdays: days,
      );
    });
  }
});

/// Basic stats for the Profile screen (PRD §37).
final sessionStatsProvider = StreamProvider.autoDispose<SessionStats>((ref) {
  final now = DateTime.now();
  return ref.watch(sessionRepositoryProvider).watchStats(
        weekStart: localWeekStart(now),
        monthStart: localMonthStart(now),
      );
});

/// One stored session for the detail screen (PRD §29).
final sessionDetailProvider = FutureProvider.autoDispose
    .family<SessionDetail?, String>((ref, sessionId) {
  return ref.watch(sessionRepositoryProvider).loadSessionDetail(sessionId);
});
