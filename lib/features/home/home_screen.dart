import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/workout_repository.dart';
import '../../domain/model/models.dart';
import '../../domain/player/duration_estimator.dart';
import '../player/player_controller.dart';

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

class HomeData {
  final WorkoutWithExercises? today;
  final Workout? next;
  final int estimatedSeconds;

  const HomeData({this.today, this.next, this.estimatedSeconds = 0});
}

final homeDataProvider = FutureProvider.autoDispose<HomeData>((ref) async {
  // Never query before the default program exists (PRD §43).
  await ref.watch(seedProvider.future);

  final repo = ref.watch(workoutRepositoryProvider);
  final today = await repo.findWorkoutForWeekday(DateTime.now().weekday);
  if (today != null) {
    return HomeData(
      today: today,
      estimatedSeconds: DurationEstimator.estimateWorkoutSeconds(today.exercises),
    );
  }
  return HomeData(next: await repo.findNextWorkout(DateTime.now().weekday));
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = ref.watch(homeDataProvider);
    final active = ref.watch(activeSessionProvider);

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
            Text('No workout scheduled today.',
                style: theme.textTheme.bodyLarge),
            if (next != null) ...[
              const SizedBox(height: 16),
              Text('Next workout', style: theme.textTheme.labelSmall),
              Text(
                '${next!.name} — ${_weekdayNames[next!.weekdays.first - 1]}',
                style: theme.textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
