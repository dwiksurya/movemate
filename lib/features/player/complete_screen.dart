import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'player_controller.dart';

/// Workout summary (PRD §27–28) shown right after the player finishes.
class CompleteScreen extends ConsumerWidget {
  const CompleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(lastSessionSummaryProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: summary == null
            ? const Text('No session to show.')
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🎉', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 8),
                  Text('WORKOUT COMPLETE',
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 32),
                  Text(summary.workoutName, style: theme.textTheme.titleLarge),
                  if (summary.finishedEarly) ...[
                    const SizedBox(height: 8),
                    Text('Finished early — progress saved.',
                        style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 32),
                  _StatTile(
                      label: 'Duration',
                      value: '${(summary.durationSec / 60).round()} min'),
                  _StatTile(
                      label: 'Exercises', value: '${summary.exercisesCount}'),
                  _StatTile(
                      label: 'Sets',
                      value: '${summary.completedSets} / ${summary.totalSets}'),
                  const SizedBox(height: 40),
                  FilledButton(
                    onPressed: () {
                      ref.read(playerControllerProvider.notifier).reset();
                      context.go('/home');
                    },
                    child: const Text('Done'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SizedBox(
        width: 220,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
