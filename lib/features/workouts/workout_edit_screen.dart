import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/db/database.dart';
import '../../data/repositories/catalog_sync.dart';
import '../../data/repositories/providers.dart';
import '../../domain/model/models.dart';
import '../../shared/utils/weekdays.dart';
import 'exercise_config_sheet.dart';

/// Create/Edit workout (PRD §13–15, PLAN §5 M2 item 2). All edits stay in a
/// local draft; Save applies name, days, and the exercise diff in one pass.
class WorkoutEditScreen extends ConsumerStatefulWidget {
  final String workoutId;

  const WorkoutEditScreen({super.key, required this.workoutId});

  @override
  ConsumerState<WorkoutEditScreen> createState() => _WorkoutEditScreenState();
}

class _WorkoutEditScreenState extends ConsumerState<WorkoutEditScreen> {
  bool get _isNew => widget.workoutId == 'new';

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();

  late bool _loading = !_isNew;
  final Set<int> _days = {};
  List<WorkoutExercise> _exercises = [];
  Set<String> _originalIds = {};
  var _draftCounter = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (!_isNew) _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded =
        await ref.read(workoutRepositoryProvider).loadWorkout(widget.workoutId);
    if (!mounted) return;
    if (loaded == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _nameController.text = loaded.workout.name;
      _descriptionController.text = loaded.workout.description ?? '';
      _notesController.text = loaded.workout.notes ?? '';
      _days.addAll(loaded.workout.weekdays);
      _exercises = List.of(loaded.exercises);
      _originalIds = loaded.exercises.map((e) => e.id).toSet();
      _loading = false;
    });
  }

  String _nextDraftId() => 'draft_${_draftCounter++}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New Workout' : 'Edit Workout'),
        actions: [
          if (!_isNew) ...[
            IconButton(
              tooltip: 'Duplicate',
              icon: const Icon(Icons.content_copy),
              onPressed: _duplicate,
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check),
            label: Text(_isNew ? 'Save Workout' : 'Save Changes'),
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Workout name',
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.words,
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Text('SCHEDULE',
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: theme.colorScheme.primary)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        FilterChip(
                          label: Text(weekdayAbbrevs[day - 1]),
                          selected: _days.contains(day),
                          onSelected: (selected) => setState(() =>
                              selected ? _days.add(day) : _days.remove(day)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Text('EXERCISES',
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary)),
                      const Spacer(),
                      Text('${_exercises.length}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_exercises.isEmpty)
                    const Text(
                        'No exercises yet. Add the first one from the library.'),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _exercises.length,
                    buildDefaultDragHandles: false,
                    onReorder: _reorder,
                    itemBuilder: (context, index) {
                      final e = _exercises[index];
                      return Card(
                        key: ValueKey(e.id),
                        child: ListTile(
                          leading: ReorderableDragStartListener(
                            index: index,
                            child: const Icon(Icons.drag_handle),
                          ),
                          title: Text(e.name),
                          subtitle: Text(configSummary(e)),
                          trailing: IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () =>
                                setState(() => _exercises.removeAt(index)),
                          ),
                          onTap: () => _configure(index),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _addExercise,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Exercise'),
                  ),
                ],
              ),
            ),
    );
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final e = _exercises.removeAt(oldIndex);
      _exercises.insert(newIndex, e);
    });
  }

  Future<void> _configure(int index) async {
    final e = _exercises[index];
    final result = await showExerciseConfigSheet(
      context,
      exerciseName: e.name,
      initial: e,
    );
    if (result == null) return;
    setState(() {
      _exercises[index] = WorkoutExercise(
        id: e.id,
        workoutId: e.workoutId,
        exerciseDbId: e.exerciseDbId,
        name: e.name,
        sortOrder: index,
        sets: result.sets,
        mode: result.mode,
        reps: result.reps,
        durationSec: result.durationSec,
        restSec: result.restSec,
        unresolved: e.unresolved,
      );
    });
  }

  Future<void> _addExercise() async {
    final picked = await context.push<ExerciseCacheRow>('/workouts/pick-exercise');
    if (picked == null) return;
    if (!mounted) return;

    // Prefetch the full detail so the exercise works offline (PLAN §4.3).
    // Best effort: offline is fine, the row itself is already cached.
    unawaited(
        ref.read(exerciseCatalogRepositoryProvider).getExercise(picked.id));

    setState(() {
      _exercises.add(WorkoutExercise(
        id: _nextDraftId(),
        workoutId: widget.workoutId,
        exerciseDbId: picked.id,
        name: picked.name,
        sortOrder: _exercises.length,
        sets: 3,
        mode: WorkoutMode.reps,
        reps: 10,
        durationSec: 45,
        restSec: 60,
        unresolved: false,
      ));
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(workoutRepositoryProvider);
      final name = _nameController.text.trim();
      final description = _descriptionController.text.trim();
      final notes = _notesController.text.trim();

      final String workoutId;
      if (_isNew) {
        workoutId = await repo.createWorkout(
          name: name,
          description: description.isEmpty ? null : description,
          notes: notes.isEmpty ? null : notes,
          weekdays: _days.toList(),
        );
        for (final e in _exercises) {
          await repo.addExercise(
            workoutId: workoutId,
            name: e.name,
            exerciseDbId: e.exerciseDbId,
            unresolved: e.unresolved,
            sets: e.sets,
            mode: e.mode,
            reps: e.reps,
            durationSec: e.durationSec,
            restSec: e.restSec,
          );
        }
      } else {
        workoutId = widget.workoutId;
        await repo.updateWorkoutMeta(
          workoutId,
          name: name,
          description: description.isEmpty ? null : description,
          notes: notes.isEmpty ? null : notes,
        );
        await repo.setWorkoutDays(workoutId, _days.toList());

        final currentIds = _exercises.map((e) => e.id).toSet();
        for (final removed in _originalIds.difference(currentIds)) {
          await repo.deleteExercise(removed);
        }
        final savedIdsInOrder = <String>[];
        for (final e in _exercises) {
          if (_originalIds.contains(e.id)) {
            await repo.updateExercise(
              e.id,
              sets: e.sets,
              mode: e.mode,
              reps: e.reps,
              durationSec: e.durationSec,
              restSec: e.restSec,
            );
            savedIdsInOrder.add(e.id);
          } else {
            final newId = await repo.addExercise(
              workoutId: workoutId,
              name: e.name,
              exerciseDbId: e.exerciseDbId,
              unresolved: e.unresolved,
              sets: e.sets,
              mode: e.mode,
              reps: e.reps,
              durationSec: e.durationSec,
              restSec: e.restSec,
            );
            savedIdsInOrder.add(newId);
          }
        }
        await repo.reorderExercises(workoutId, savedIdsInOrder);
      }

      if (mounted) Navigator.of(context).pop(workoutId);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _duplicate() async {
    final newId =
        await ref.read(workoutRepositoryProvider).duplicateWorkout(widget.workoutId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout duplicated as "… Copy".')));
    Navigator.of(context).pop(newId);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text(
            'This workout and its past sessions will be removed. This cannot be undone.'),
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
    if (confirmed != true) return;
    await ref.read(workoutRepositoryProvider).deleteWorkout(widget.workoutId);
    if (mounted) Navigator.of(context).pop();
  }
}

/// Human-readable one-line config, e.g. "3 sets × 10 reps • Rest 60s" (PRD §14).
String configSummary(WorkoutExercise e) {
  final rest = 'Rest ${e.restSec}s';
  switch (e.mode) {
    case WorkoutMode.reps:
      return '${e.sets} sets × ${e.reps ?? 0} reps • $rest';
    case WorkoutMode.duration:
      return '${e.sets} sets × ${e.durationSec ?? 0} sec • $rest';
    case WorkoutMode.perSide:
      return '${e.sets} sets × ${e.reps ?? 0} reps per side • $rest';
  }
}
