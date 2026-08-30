import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../exercises/library_providers.dart';

/// Pick an exercise from the catalog cache to add to a workout (PRD §13).
/// Pops with the selected [ExerciseCacheRow]; the editor then configures it.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final bodyParts = ref.watch(bodyPartFilterProvider);
    final selectedBodyPart = ref.watch(libraryBodyPartProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Exercise')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search exercises…',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (value) => ref
                  .read(libraryQueryProvider.notifier)
                  .state = value,
            ),
          ),
          SizedBox(
            height: 40,
            child: bodyParts.maybeWhen(
              data: (parts) => ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final part in parts)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(part),
                        selected: selectedBodyPart == part,
                        onSelected: (selected) => ref
                            .read(libraryBodyPartProvider.notifier)
                            .state = selected ? part : null,
                      ),
                    ),
                ],
              ),
              orElse: () => const SizedBox.shrink(),
            ),
          ),
          Expanded(
            child: library.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Failed to load: $e')),
              data: (rows) => rows.isEmpty
                  ? const Center(child: Text('No exercises match.'))
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        return ListTile(
                          title: Text(row.name),
                          subtitle: row.equipment == null
                              ? null
                              : Text(row.equipment!),
                          onTap: () => Navigator.of(context).pop(row),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
