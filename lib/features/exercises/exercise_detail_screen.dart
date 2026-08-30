import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/catalog_sync.dart';
import 'library_providers.dart';

/// Exercise detail (PRD §17): animation, target muscle, equipment,
/// instructions and tips, favorite toggle.
class ExerciseDetailScreen extends ConsumerWidget {
  final String exerciseId;

  const ExerciseDetailScreen({super.key, required this.exerciseId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(exerciseDetailProvider(exerciseId));
    final isFavorite =
        ref.watch(favoriteProvider(exerciseId)).valueOrNull ?? false;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: detail.valueOrNull?.name != null
            ? Text(detail.valueOrNull!.name)
            : const Text('Exercise'),
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e')),
        data: (row) {
          if (row == null) {
            return const Center(child: Text('Exercise not available offline.'));
          }
          final instructions = (row.instructions ?? '')
              .split('\n')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (row.imageUrl != null)
                Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CachedNetworkImage(
                      imageUrl: row.imageUrl!,
                      height: 280,
                      fit: BoxFit.contain,
                      placeholder: (_, _) => const SizedBox(
                        height: 280,
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      errorWidget: (_, _, _) => const SizedBox(
                        height: 280,
                        child: Center(child: Icon(Icons.broken_image, size: 48)),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(row.name, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (row.bodyPart != null) Chip(label: Text(row.bodyPart!)),
                  if (row.target != null)
                    Chip(label: Text('Target: ${row.target!}')),
                  if (row.equipment != null)
                    Chip(label: Text(row.equipment!)),
                ],
              ),
              if (row.secondaryMuscles != null &&
                  row.secondaryMuscles!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Secondary muscles', style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(row.secondaryMuscles!.replaceAll(RegExp(r'[\[\]"]'), '')),
              ],
              if (instructions.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Instructions', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                for (var i = 0; i < instructions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i + 1}. ',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold)),
                        Expanded(child: Text(instructions[i])),
                      ],
                    ),
                  ),
              ],
              if (row.tips != null && row.tips!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('💡 ${row.tips!}'),
                ),
              ],
              const SizedBox(height: 32),
            ],
          );
        },
      ),
      floatingActionButton: detail.valueOrNull == null
          ? null
          : FloatingActionButton(
              onPressed: () => ref
                  .read(exerciseCatalogRepositoryProvider)
                  .toggleFavorite(exerciseId),
              child: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border),
            ),
    );
  }
}
