import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/model/models.dart';

/// Result of the per-exercise configuration sheet (PRD §15).
class ExerciseConfigResult {
  final int sets;
  final WorkoutMode mode;
  final int? reps;
  final int? durationSec;
  final int restSec;

  const ExerciseConfigResult({
    required this.sets,
    required this.mode,
    required this.reps,
    required this.durationSec,
    required this.restSec,
  });
}

/// Edits sets / reps / duration / per-side / rest of one exercise (PRD §15).
Future<ExerciseConfigResult?> showExerciseConfigSheet(
  BuildContext context, {
  required String exerciseName,
  required WorkoutExercise initial,
}) {
  return showModalBottomSheet<ExerciseConfigResult>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ConfigSheet(exerciseName: exerciseName, initial: initial),
  );
}

class _ConfigSheet extends StatefulWidget {
  final String exerciseName;
  final WorkoutExercise initial;

  const _ConfigSheet({required this.exerciseName, required this.initial});

  @override
  State<_ConfigSheet> createState() => _ConfigSheetState();
}

class _ConfigSheetState extends State<_ConfigSheet> {
  late WorkoutMode _mode;
  late final TextEditingController _sets;
  late final TextEditingController _reps;
  late final TextEditingController _duration;
  late final TextEditingController _rest;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _mode = e.mode;
    _sets = TextEditingController(text: '${e.sets}');
    _reps = TextEditingController(text: '${e.reps ?? 10}');
    _duration = TextEditingController(text: '${e.durationSec ?? 45}');
    _rest = TextEditingController(text: '${e.restSec}');
  }

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    _duration.dispose();
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.exerciseName,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            SegmentedButton<WorkoutMode>(
              segments: const [
                ButtonSegment(
                    value: WorkoutMode.reps,
                    icon: Icon(Icons.repeat),
                    label: Text('Reps')),
                ButtonSegment(
                    value: WorkoutMode.duration,
                    icon: Icon(Icons.timer_outlined),
                    label: Text('Duration')),
                ButtonSegment(
                    value: WorkoutMode.perSide,
                    icon: Icon(Icons.swap_horiz),
                    label: Text('Per Side')),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) =>
                  setState(() => _mode = selection.first),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _numberField(
                    controller: _sets,
                    label: 'Sets',
                    min: 1,
                    max: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _mode == WorkoutMode.duration
                      ? _numberField(
                          controller: _duration,
                          label: 'Duration (sec)',
                          min: 5,
                          max: 600,
                        )
                      : _numberField(
                          controller: _reps,
                          label: 'Reps',
                          min: 1,
                          max: 100,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _numberField(
                    controller: _rest,
                    label: 'Rest (sec)',
                    min: 0,
                    max: 600,
                  ),
                ),
              ],
            ),
            if (_mode == WorkoutMode.perSide) ...[
              const SizedBox(height: 8),
              Text('Each set runs left side, then right side.',
                  style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
    required int min,
    required int max,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      validator: (value) {
        final n = int.tryParse(value ?? '');
        if (n == null || n < min || n > max) return '$min–$max';
        return null;
      },
    );
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(ExerciseConfigResult(
      sets: int.parse(_sets.text),
      mode: _mode,
      reps: _mode == WorkoutMode.duration ? null : int.parse(_reps.text),
      durationSec:
          _mode == WorkoutMode.duration ? int.parse(_duration.text) : null,
      restSec: int.parse(_rest.text),
    ));
  }
}
