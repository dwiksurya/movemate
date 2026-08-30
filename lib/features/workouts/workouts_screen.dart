import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/providers.dart';
import '../../data/repositories/workout_repository.dart';
import '../../shared/utils/weekdays.dart';
import 'workouts_providers.dart';

/// Workouts tab (PRD §30, PLAN §5 M2): weekly schedule grid + routine list.
class WorkoutsScreen extends ConsumerWidget {
  const WorkoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(weeklyScheduleProvider);
    final workouts = ref.watch(workoutsListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Workouts')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/workouts/edit/new'),
        icon: const Icon(Icons.add),
        label: const Text('New Workout'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          _WeeklyScheduleCard(schedule: schedule),
          const SizedBox(height: 24),
          Text('ROUTINES',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 8),
          workouts.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Failed to load: $e'),
            data: (list) => list.isEmpty
                ? const Text('No workouts yet. Create your first one!')
                : Column(
                    children: [
                      for (final w in list)
                        _WorkoutCard(
                          key: ValueKey(w.workout.id),
                          summary: w,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyScheduleCard extends ConsumerWidget {
  final AsyncValue<List<ScheduleEntry>> schedule;

  const _WeeklyScheduleCard({required this.schedule});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('WEEKLY SCHEDULE',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: theme.colorScheme.primary)),
            const SizedBox(height: 8),
            schedule.when(
              loading: () => const SizedBox(
                  height: 64, child: Center(child: CircularProgressIndicator())),
              error: (e, _) => Text('Failed to load: $e'),
              data: (entries) {
                final byDay = <int, List<ScheduleEntry>>{};
                for (final e in entries) {
                  byDay.putIfAbsent(e.weekday, () => []).add(e);
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showDaySheet(context, ref, day),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              children: [
                                Text(weekdayAbbrevs[day - 1],
                                    style: theme.textTheme.labelSmall?.copyWith(
                                        color: theme.colorScheme.onSurfaceVariant)),
                                const SizedBox(height: 4),
                                ...?_dayChips(theme, byDay[day]),
                                if (byDay[day] == null || byDay[day]!.isEmpty)
                                  Text('—',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<Widget>? _dayChips(ThemeData theme, List<ScheduleEntry>? entries) {
    if (entries == null || entries.isEmpty) return null;
    return [
      for (final e in entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            decoration: BoxDecoration(
              color: e.isDefault
                  ? theme.colorScheme.primaryContainer
                  : theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              e.workoutName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall,
            ),
          ),
        ),
    ];
  }

  void _showDaySheet(BuildContext context, WidgetRef ref, int day) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _DaySheet(day: day),
    );
  }
}

/// Manage one weekday: open/remove scheduled workouts or add another (PRD §30).
class _DaySheet extends ConsumerWidget {
  final int day;

  const _DaySheet({required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(workoutRepositoryProvider);
    final schedule =
        ref.watch(weeklyScheduleProvider).valueOrNull ?? const <ScheduleEntry>[];
    final workouts =
        ref.watch(workoutsListProvider).valueOrNull ?? const <WorkoutSummary>[];
    final onDay = schedule.where((e) => e.weekday == day).toList();
    final addable = workouts
        .where((w) => !onDay.any((e) => e.workoutId == w.workout.id))
        .toList();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(weekdayNames[day - 1],
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            for (final e in onDay)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.fitness_center),
                title: Text(e.workoutName),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/workouts/edit/${e.workoutId}');
                },
                trailing: IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: 'Remove from $day',
                  onPressed: () => repo.removeSlot(e.slotId),
                ),
              ),
            if (addable.isNotEmpty) ...[
              const Divider(),
              Text('Add workout to ${weekdayNames[day - 1]}',
                  style: Theme.of(context).textTheme.labelMedium),
              for (final w in addable)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.add),
                  title: Text(w.workout.name),
                  onTap: () =>
                      repo.addWorkoutToDay(w.workout.id, day),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkoutCard extends ConsumerWidget {
  final WorkoutSummary summary;

  const _WorkoutCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final repo = ref.watch(workoutRepositoryProvider);
    final workout = summary.workout;

    return Card(
      child: ListTile(
        title: Row(
          children: [
            Expanded(child: Text(workout.name, style: theme.textTheme.titleMedium)),
            if (workout.isDefault)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Default',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
              ),
          ],
        ),
        subtitle: Text(
          '${summary.exerciseCount} exercises',
        ),
        onTap: () => context.push('/workouts/edit/${workout.id}'),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            switch (action) {
              case 'duplicate':
                await repo.duplicateWorkout(workout.id);
              case 'delete':
                final confirmed = await _confirmDelete(context, workout.name);
                if (confirmed == true) {
                  await repo.deleteWorkout(workout.id);
                }
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context, String name) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout?'),
        content: Text(
            '"$name" and its past sessions will be removed. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
