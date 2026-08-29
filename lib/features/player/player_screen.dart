import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../domain/model/models.dart';
import '../../domain/player/player_step.dart';
import '../../domain/player/state_machine.dart';
import 'player_controller.dart';

/// Guided workout player (PRD §18–26): prep countdown, timed/rep work
/// steps, rest with next preview, pause overlay, finish confirmation.
class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({super.key});

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen> {
  bool _navigatingToSummary = false;

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(playerControllerProvider);
    final snapshot = ui.snapshot;

    if (snapshot != null && snapshot.phase == PlayerPhase.finished) {
      _navigateToSummary();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ui.workoutName ?? 'Workout'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: !ui.active || snapshot == null
            ? _EmptyBody(onBack: () => context.go('/home'))
            : Stack(
                children: [
                  _StepBody(snapshot: snapshot),
                  if (snapshot.paused) _PausedOverlay(snapshot: snapshot),
                ],
              ),
      ),
    );
  }

  void _navigateToSummary() {
    if (_navigatingToSummary) return;
    _navigatingToSummary = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.go('/complete');
    });
  }
}

class _EmptyBody extends StatelessWidget {
  final VoidCallback onBack;

  const _EmptyBody({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('No workout running.'),
          const SizedBox(height: 12),
          FilledButton.tonal(onPressed: onBack, child: const Text('Back')),
        ],
      ),
    );
  }
}

class _StepBody extends ConsumerWidget {
  final PlayerSnapshot snapshot;

  const _StepBody({required this.snapshot});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = snapshot.currentStep;

    return Column(
      children: [
        Expanded(
          child: switch (step) {
            PrepStep s => _PrepView(step: s, remaining: snapshot.remaining),
            WorkStep s => _WorkView(step: s),
            RestStep s => _RestView(step: s, remaining: snapshot.remaining),
            CompletedStep() => const Center(child: CircularProgressIndicator()),
          },
        ),
        _BottomControls(
          paused: snapshot.paused,
          resting: step is RestStep,
        ),
      ],
    );
  }
}

class _PhaseLabel extends StatelessWidget {
  final String text;

  const _PhaseLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    );
  }
}

class _PrepView extends StatelessWidget {
  final PrepStep step;
  final Duration remaining;

  const _PrepView({required this.step, required this.remaining});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _PhaseLabel('GET READY'),
          const SizedBox(height: 16),
          Text('${remaining.inSeconds.clamp(0, 999)}',
              style: theme.textTheme.displayLarge),
          const SizedBox(height: 16),
          Text(step.exerciseName, style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }
}

class _WorkView extends ConsumerWidget {
  final WorkStep step;

  const _WorkView({required this.step});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final remaining = ref.watch(playerControllerProvider).snapshot?.remaining ??
        Duration.zero;

    final sideLabel = switch (step.side) {
      Side.left => 'LEFT',
      Side.right => 'RIGHT',
      Side.none => null,
    };

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _PhaseLabel('SET ${step.setNumber} OF ${step.totalSets}'),
          const SizedBox(height: 12),
          Text(step.exerciseName,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center),
          if (sideLabel != null) ...[
            const SizedBox(height: 8),
            Chip(label: Text(sideLabel)),
          ],
          const SizedBox(height: 32),
          if (step.isTimed) ...[
            Text(_format(remaining), style: theme.textTheme.displayLarge),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 48),
              child: LinearProgressIndicator(
                value: step.targetDurationSec == null
                    ? null
                    : 1 -
                        remaining.inMilliseconds /
                            (step.targetDurationSec! * 1000),
                minHeight: 8,
              ),
            ),
          ] else ...[
            Text('${step.targetReps ?? 0} REPS',
                style: theme.textTheme.displayLarge),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () =>
                  ref.read(playerControllerProvider.notifier).completeSet(),
              icon: const Icon(Icons.check),
              label: const Text('Complete Set'),
            ),
          ],
        ],
      ),
    );
  }
}

class _RestView extends ConsumerWidget {
  final RestStep step;
  final Duration remaining;

  const _RestView({required this.step, required this.remaining});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final next = step.nextExerciseName;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _PhaseLabel('REST'),
          const SizedBox(height: 16),
          Text(_format(remaining), style: theme.textTheme.displayLarge),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: LinearProgressIndicator(
              value: step.seconds == 0
                  ? null
                  : 1 - remaining.inMilliseconds / (step.seconds * 1000),
              minHeight: 8,
            ),
          ),
          if (next != null) ...[
            const SizedBox(height: 24),
            Text('Next', style: theme.textTheme.labelSmall),
            Text('$next — Set ${step.nextSetNumber}',
                style: theme.textTheme.titleMedium),
          ],
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () =>
                ref.read(playerControllerProvider.notifier).skipRest(),
            child: const Text('Skip Rest'),
          ),
        ],
      ),
    );
  }
}

class _BottomControls extends ConsumerWidget {
  final bool paused;
  final bool resting;

  const _BottomControls({required this.paused, required this.resting});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playerControllerProvider.notifier);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton.filledTonal(
            onPressed: paused ? null : controller.pause,
            icon: const Icon(Icons.pause),
            tooltip: 'Pause',
          ),
          IconButton.filledTonal(
            onPressed: paused ? null : controller.skip,
            icon: const Icon(Icons.skip_next),
            tooltip: 'Skip',
          ),
          TextButton(
            onPressed: () => _confirmFinish(context, controller),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmFinish(
      BuildContext context, PlayerController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Finish workout?'),
        content: const Text('Your progress will be saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) controller.finishWorkout();
  }
}

/// Pause screen per PRD §24: Resume / Restart Set / Finish Workout.
class _PausedOverlay extends ConsumerWidget {
  final PlayerSnapshot snapshot;

  const _PausedOverlay({required this.snapshot});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playerControllerProvider.notifier);
    return Container(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('WORKOUT PAUSED',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: controller.resume,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Resume'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: controller.restartSet,
            child: const Text('Restart Set'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: controller.finishWorkout,
            child: const Text('Finish Workout'),
          ),
        ],
      ),
    );
  }
}

String _format(Duration d) {
  final total = d.inSeconds.clamp(0, 359999);
  final m = (total ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
