import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/session_repository.dart';
import '../../domain/model/models.dart';
import '../../shared/utils/dates.dart';
import 'history_providers.dart';

/// One stored session: summary header + per-exercise set lines (PRD §29).
class SessionDetailScreen extends ConsumerWidget {
  final String sessionId;

  const SessionDetailScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(sessionDetailProvider(sessionId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Details')),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load session: $e')),
        data: (d) {
          if (d == null) {
            return const Center(child: Text('Session not found.'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(d.workoutName, style: theme.textTheme.headlineSmall),
              Text(
                '${fullDateLabel(d.startedAt)} • '
                '${(d.durationSec / 60).round()} min'
                '${d.finishedEarly ? ' • finished early' : ''}',
                style: theme.textTheme.bodyMedium,
              ),
              if (d.rating != null) ...[
                const SizedBox(height: 8),
                _RatingLine(rating: d.rating!),
              ],
              if (d.notes != null && d.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('“${d.notes!}”', style: theme.textTheme.bodyLarge),
              ],
              const SizedBox(height: 16),
              if (d.exercises.isEmpty)
                Text('No sets were recorded.',
                    style: theme.textTheme.bodyMedium),
              for (final exercise in d.exercises) ...[
                Text(exercise.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                for (final line in _mergedSetLines(exercise.sets))
                  Padding(
                    padding: const EdgeInsets.only(left: 12, bottom: 2),
                    child: Text(line, style: theme.textTheme.bodyLarge),
                  ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _RatingLine extends StatelessWidget {
  final int rating;

  const _RatingLine({required this.rating});

  @override
  Widget build(BuildContext context) {
    final emojis = const ['😫', '😕', '😐', '🙂', '🔥'];
    return Row(
      children: [
        for (var i = 0; i < emojis.length; i++)
          Opacity(
            opacity: i == rating - 1 ? 1 : 0.25,
            child: Text(emojis[i], style: const TextStyle(fontSize: 20)),
          ),
      ],
    );
  }
}

/// Collapses per-side halves into one line: 'L: 10, R: 12'.
List<String> _mergedSetLines(List<SetLine> sets) {
  final byNumber = <int, List<SetLine>>{};
  for (final s in sets) {
    byNumber.putIfAbsent(s.setNumber, () => []).add(s);
  }

  final lines = <String>[];
  for (final entry in byNumber.entries) {
    final group = entry.value;
    final perSide = group.any((s) => s.side != Side.none);
    final parts = [
      for (final s in group) '${_sideTag(s.side, perSide)}${_describe(s)}',
    ];
    lines.add('Set ${entry.key}: ${parts.join(', ')}');
  }
  return lines;
}

String _sideTag(Side side, bool perSide) =>
    perSide ? (side == Side.left ? 'L: ' : 'R: ') : '';

String _describe(SetLine s) {
  if (s.durationSec != null) return '${s.durationSec} sec';
  final reps = s.reps ?? 0;
  final weight = s.weight;
  if (weight == null) return '$reps reps';
  final shown = weight == weight.roundToDouble()
      ? weight.round().toString()
      : weight.toString();
  return '$shown kg × $reps';
}
