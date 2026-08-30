import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/session_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/model/models.dart';
import '../../domain/player/duration_estimator.dart';
import '../../shared/utils/dates.dart';
import '../../shared/utils/weekdays.dart';
import '../history/history_providers.dart';
import '../player/player_controller.dart';

class HomeData {
  final WorkoutWithExercises? today;
  final Workout? next;
  final int estimatedSeconds;

  const HomeData({this.today, this.next, this.estimatedSeconds = 0});
}

/// Re-emits whenever the schedule or workouts change so edits in the Workouts
/// tab are reflected immediately (DoD M2: Drift stream reaktif).
final homeDataProvider = StreamProvider.autoDispose<HomeData>((ref) async* {
  // Never query before the default program exists (PRD §43).
  await ref.watch(seedProvider.future);

  final repo = ref.watch(workoutRepositoryProvider);
  final weekday = DateTime.now().weekday;

  await for (final _ in repo.watchSchedule()) {
    final today = await repo.findWorkoutForWeekday(weekday);
    if (today != null) {
      yield HomeData(
        today: today,
        estimatedSeconds:
            DurationEstimator.estimateWorkoutSeconds(today.exercises),
      );
    } else {
      yield HomeData(next: await repo.findNextWorkout(weekday));
    }
  }
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeDataProvider);
    final active = ref.watch(activeSessionProvider);
    final progress = ref.watch(weeklyProgressProvider);
    final history = ref.watch(historyEntriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('MoveMate')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          active.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (session) => session == null
                ? const SizedBox.shrink()
                : _ResumeCard(
                    onResume: () async {
                      await ref
                          .read(playerControllerProvider.notifier)
                          .resumeActiveSession();
                      if (context.mounted) context.push('/player');
                    },
                  ),
          ),
          home.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Failed to load: $e'),
            data: (d) {
              final today = d.today;
              if (today != null) {
                return _TodayWorkoutCard(
                  name: today.workout.name,
                  exerciseCount: today.exercises.length,
                  estimatedMinutes: (d.estimatedSeconds / 60).round(),
                  onStart: () async {
                    await ref
                        .read(playerControllerProvider.notifier)
                        .startWorkout(today.workout.id);
                    if (context.mounted) context.push('/player');
                  },
                );
              }
              return _RestDayCard(next: d.next);
            },
          ),
          progress.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (p) => _WeeklyProgressCard(progress: p),
          ),
          history.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (entries) => entries.isEmpty
                ? const SizedBox.shrink()
                : _RecentWorkoutCard(entry: entries.first),
          ),
        ],
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  final Future<void> Function() onResume;

  const _ResumeCard({required this.onResume});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.play_circle_outline),
        title: const Text('Workout in progress'),
        subtitle: const Text('Continue where you left off.'),
        trailing: FilledButton.tonal(
          onPressed: onResume,
          child: const Text('Resume'),
        ),
      ),
    );
  }
}

class _TodayWorkoutCard extends StatelessWidget {
  final String name;
  final int exerciseCount;
  final int estimatedMinutes;
  final Future<void> Function() onStart;

  const _TodayWorkoutCard({
    required this.name,
    required this.exerciseCount,
    required this.estimatedMinutes,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("TODAY'S WORKOUT",
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 8),
            Text(name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('$exerciseCount Exercises • ≈ $estimatedMinutes min',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Workout'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RestDayCard extends StatelessWidget {
  final Workout? next;

  const _RestDayCard({required this.next});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('REST DAY',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 8),
            Text('Recovery is part of the workout.',
                style: theme.textTheme.bodyLarge),
            if (next != null) ...[
              const SizedBox(height: 16),
              Text('Next workout', style: theme.textTheme.labelSmall),
              Text(
                '${next!.name} — ${weekdayNames[next!.weekdays.first - 1]}',
                style: theme.textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// THIS WEEK strip (PRD §6): ✓ for days with a completed session, — for the
/// rest, plus the completed/scheduled ratio.
class _WeeklyProgressCard extends StatelessWidget {
  final WeeklyProgress progress;

  const _WeeklyProgressCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = progress.completedWeekdays;
    final scheduled = progress.scheduledWeekdays;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('THIS WEEK',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var day = 1; day <= 7; day++)
                  Column(
                    children: [
                      Text(
                        day.weekdayAbbrev,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: scheduled.contains(day)
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: done.contains(day)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        done.contains(day) ? '✓' : '—',
                        style: TextStyle(
                          color: done.contains(day)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${progress.completedOfScheduled} / '
              '${progress.scheduledCount} workouts',
              style: theme.textTheme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Last completed workout (PRD §6) — tap opens the session detail.
class _RecentWorkoutCard extends StatelessWidget {
  final HistoryEntry entry;

  const _RecentWorkoutCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/workouts/history/${entry.sessionId}'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('RECENT WORKOUT',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.primary)),
              const SizedBox(height: 8),
              Text(entry.workoutName, style: theme.textTheme.titleLarge),
              Text(historyDateLabel(entry.startedAt),
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(
                '${(entry.durationSec / 60).round()} min • '
                '${entry.exercisesCount} exercises • ${entry.setsCount} sets',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
