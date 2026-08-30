import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/repositories/providers.dart';
import 'player_controller.dart';

/// Workout summary (PRD §27–28) shown right after the player finishes,
/// with optional rating + notes saved into the session.
class CompleteScreen extends ConsumerStatefulWidget {
  const CompleteScreen({super.key});

  @override
  ConsumerState<CompleteScreen> createState() => _CompleteScreenState();
}

class _CompleteScreenState extends ConsumerState<CompleteScreen> {
  int? _rating;
  late final TextEditingController _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(lastSessionSummaryProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: summary == null
            ? const Text('No session to show.')
            : SingleChildScrollView(
                child: Column(
                  children: [
                    const Text('🎉', style: TextStyle(fontSize: 56)),
                    const SizedBox(height: 8),
                    Text('WORKOUT COMPLETE',
                        style: theme.textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 32),
                    Text(summary.workoutName,
                        style: theme.textTheme.titleLarge),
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
                        label: 'Exercises',
                        value: '${summary.exercisesCount}'),
                    _StatTile(
                        label: 'Sets',
                        value:
                            '${summary.completedSets} / ${summary.totalSets}'),
                    const SizedBox(height: 32),
                    Text('How was your workout?',
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _RatingRow(
                      selected: _rating,
                      onSelect: (r) => setState(() => _rating = r),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 40, vertical: 16),
                      child: TextField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Notes (optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => _done(summary.sessionId),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Future<void> _done(String sessionId) async {
    await ref.read(sessionRepositoryProvider).updateSessionFeedback(
          sessionId: sessionId,
          rating: _rating,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
    if (!mounted) return;
    ref.read(playerControllerProvider.notifier).reset();
    if (mounted) context.go('/home');
  }
}

/// Emoji scale per PRD §28: 😫 😕 😐 🙂 🔥.
class _RatingRow extends StatelessWidget {
  final int? selected;
  final ValueChanged<int> onSelect;

  const _RatingRow({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final emojis = const ['😫', '😕', '😐', '🙂', '🔥'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < emojis.length; i++)
          IconButton(
            icon: Text(emojis[i],
                style: TextStyle(
                    fontSize: selected == i + 1 ? 34 : 26,
                    color: selected == i + 1
                        ? Theme.of(context).colorScheme.primary
                        : null)),
            onPressed: () => onSelect(i + 1),
          ),
      ],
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
