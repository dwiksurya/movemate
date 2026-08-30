import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/db/database.dart';
import '../../data/repositories/catalog_sync.dart';
import 'library_providers.dart';

/// Exercise Library tab (PRD §16/§40): search, filters, favorites — served
/// entirely from the local cache (PLAN §4.3).
class ExercisesScreen extends ConsumerStatefulWidget {
  const ExercisesScreen({super.key});

  @override
  ConsumerState<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends ConsumerState<ExercisesScreen> {
  @override
  void initState() {
    super.initState();
    // First visit downloads the catalog once (PLAN §4.3).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(catalogSyncProvider.notifier).syncIfNeverSynced();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(catalogSyncProvider);
    final library = ref.watch(libraryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercises'),
        actions: [
          if (sync.catalogSize != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text('${sync.catalogSize} exercises',
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
          IconButton(
            icon: sync.syncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync),
            tooltip: 'Sync catalog',
            onPressed: sync.syncing
                ? null
                : () => ref.read(catalogSyncProvider.notifier).sync(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              onChanged: (v) =>
                  ref.read(libraryQueryProvider.notifier).state = v,
              decoration: InputDecoration(
                hintText: 'Search exercise…',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const _FilterBar(),
          if (sync.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Sync failed: ${sync.error}',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: library.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Failed to load: $e')),
              data: (rows) => rows.isEmpty
                  ? const _EmptyLibrary(syncing: false)
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (_, i) => _ExerciseTile(row: rows[i]),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bodyParts = ref.watch(bodyPartFilterProvider).valueOrNull ?? const [];
    final equipment = ref.watch(equipmentFilterProvider).valueOrNull ?? const [];
    final targets = ref.watch(targetFilterProvider).valueOrNull ?? const [];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          FilterChip(
            selected: ref.watch(libraryFavoritesOnlyProvider),
            onSelected: (v) =>
                ref.read(libraryFavoritesOnlyProvider.notifier).state = v,
            label: const Text('♥ Favorites'),
          ),
          const SizedBox(width: 8),
          _FilterDropdown(
            hint: 'Body part',
            values: bodyParts,
            selected: ref.watch(libraryBodyPartProvider),
            onChanged: (v) =>
                ref.read(libraryBodyPartProvider.notifier).state = v,
          ),
          const SizedBox(width: 8),
          _FilterDropdown(
            hint: 'Equipment',
            values: equipment,
            selected: ref.watch(libraryEquipmentProvider),
            onChanged: (v) =>
                ref.read(libraryEquipmentProvider.notifier).state = v,
          ),
          const SizedBox(width: 8),
          _FilterDropdown(
            hint: 'Target',
            values: targets,
            selected: ref.watch(libraryTargetProvider),
            onChanged: (v) => ref.read(libraryTargetProvider.notifier).state = v,
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String hint;
  final List<String> values;
  final String? selected;
  final void Function(String?) onChanged;

  const _FilterDropdown({
    required this.hint,
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButton<String?>(
      value: selected,
      hint: Text(hint),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('All'),
        ),
        for (final v in values)
          DropdownMenuItem<String?>(value: v, child: Text(v)),
      ],
      onChanged: onChanged,
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  final ExerciseCacheRow row;

  const _ExerciseTile({required this.row});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: row.gifUrl == null
            ? const Icon(Icons.fitness_center)
            : CachedNetworkImage(
                imageUrl: row.gifUrl!,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                placeholder: (_, _) => const SizedBox(
                  width: 56,
                  height: 56,
                  child: Center(
                      child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )),
                ),
                errorWidget: (_, _, _) => const SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(Icons.broken_image),
                ),
              ),
      ),
      title: Text(row.name),
      subtitle: Text(
        [
          if (row.bodyPart != null) row.bodyPart!,
          if (row.target != null) row.target!,
          if (row.equipment != null) row.equipment!,
        ].join(' • '),
      ),
      onTap: () => context.push('/exercises/detail/${Uri.encodeComponent(row.id)}'),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  final bool syncing;

  const _EmptyLibrary({required this.syncing});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          syncing
              ? 'Downloading exercise catalog…'
              : 'No exercises found.\nTap the sync icon to download the catalog.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
