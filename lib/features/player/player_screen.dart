import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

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
  void initState() {
    super.initState();
    // Keep the screen alive mid-set (PRD §25). The timestamp-based timer
    // stays correct even if the OS still puts the app to sleep.
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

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
    final images = ref.watch(playerControllerProvider).exerciseImageUrls;
    final imageUrl =
        step.exerciseIndex >= 0 && step.exerciseIndex < images.length
            ? images[step.exerciseIndex]
            : null;

    return Column(
      children: [
        Expanded(
          // Fade/slide between phases (prep → work → rest) instead of a hard
          // cut — M5 polish (PLAN §5 M5: animasi transisi player).
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey(
                  '${step.runtimeType}-${step.exerciseIndex}-${step.setNumber}-${step is WorkStep ? step.side.name : ''}'),
              child: switch (step) {
                PrepStep s => _PrepView(step: s, remaining: snapshot.remaining),
                WorkStep s => _WorkView(
                    step: s, imageUrl: imageUrl, remaining: snapshot.remaining),
                RestStep s => _RestView(step: s, remaining: snapshot.remaining),
                CompletedStep() => const Center(
                    child: CircularProgressIndicator()),
              },
            ),
          ),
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

class _WorkView extends ConsumerStatefulWidget {
  final WorkStep step;
  final String? imageUrl;
  final Duration remaining;

  const _WorkView({
    required this.step,
    required this.imageUrl,
    required this.remaining,
  });

  @override
  ConsumerState<_WorkView> createState() => _WorkViewState();
}

class _WorkViewState extends ConsumerState<_WorkView> {
  /// Optional weight for this set (PRD §28); kept across sets of the same
  /// exercise so the user types it once.
  late final TextEditingController _weightController =
      TextEditingController(text: _lastWeightText(widget.step.exerciseIndex));

  String _lastWeightText(int exerciseIndex) {
    final w = ref
        .read(playerControllerProvider.notifier)
        .lastWeightFor(exerciseIndex);
    if (w == null) return '';
    return w == w.roundToDouble() ? w.round().toString() : '$w';
  }

  @override
  void didUpdateWidget(covariant _WorkView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Moving to another exercise pre-fills the weight last used for it.
    if (oldWidget.step.exerciseIndex != widget.step.exerciseIndex) {
      _weightController.text = _lastWeightText(widget.step.exerciseIndex);
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  double? _parsedWeight() =>
      double.tryParse(_weightController.text.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final remaining = widget.remaining;
    final theme = Theme.of(context);
    final controller = ref.read(playerControllerProvider.notifier);

    final sideLabel = switch (step.side) {
      Side.left => 'LEFT',
      Side.right => 'RIGHT',
      Side.none => null,
    };

    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 24),
          _PhaseLabel('SET ${step.setNumber} OF ${step.totalSets}'),
          const SizedBox(height: 8),
          Text(step.exerciseName,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center),
          if (sideLabel != null) ...[
            const SizedBox(height: 8),
            Chip(label: Text(sideLabel)),
          ],
          _ExerciseImage(imageUrl: widget.imageUrl),
          if (step.isTimed) ...[
            Text(_format(remaining), style: theme.textTheme.displayLarge),
            const SizedBox(height: 16),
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
            const SizedBox(height: 12),
            SizedBox(
              width: 150,
              child: TextField(
                controller: _weightController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  labelText: 'Weight (kg)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () =>
                  controller.completeSet(weight: _parsedWeight()),
              icon: const Icon(Icons.check),
              label: Text(step.isPerSide
                  ? 'Complete ${sideLabel ?? ''}'.trim()
                  : 'Complete Set'),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Exercise animation/image area (PRD §18). Rendered purely from the local
/// image cache — the player never touches the network (PRD §46).
class _ExerciseImage extends StatelessWidget {
  final String? imageUrl;

  const _ExerciseImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CachedNetworkImage(
          imageUrl: imageUrl!,
          height: 180,
          fit: BoxFit.contain,
          placeholder: (_, _) => const SizedBox(height: 180, width: 180),
          errorWidget: (_, _, _) => const SizedBox(height: 8),
        ),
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
            onPressed: paused ? null : controller.previous,
            icon: const Icon(Icons.skip_previous),
            tooltip: 'Previous',
          ),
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
