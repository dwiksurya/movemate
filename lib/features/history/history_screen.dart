import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/utils/dates.dart';
import 'history_providers.dart';

/// All workouts the user has done, grouped by local day (PRD §29).
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(historyEntriesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Workout History')),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load history: $e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Text(
                'No workouts yet.\nComplete your first workout to see it here.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final entry = list[i];
              final label = historyDateLabel(entry.startedAt);
              final showHeader =
                  i == 0 || historyDateLabel(list[i - 1].startedAt) != label;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showHeader)
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: Text(label,
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: theme.colorScheme.primary)),
                    ),
                  Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      title: Text(entry.workoutName),
                      subtitle: Text(
                        '${(entry.durationSec / 60).round()} min • '
                        '${entry.setsCount} sets'
                        '${entry.finishedEarly ? ' • finished early' : ''}',
                      ),
                      trailing: entry.rating != null
                          ? _ratingEmoji(entry.rating!)
                          : const Icon(Icons.chevron_right),
                      onTap: () =>
                          context.push('/workouts/history/${entry.sessionId}'),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Rating emoji per PRD §28 (😫 😕 😐 🙂 🔥).
Widget _ratingEmoji(int rating) => Text(
      const ['😫', '😕', '😐', '🙂', '🔥'][(rating - 1).clamp(0, 4)],
      style: const TextStyle(fontSize: 20),
    );
