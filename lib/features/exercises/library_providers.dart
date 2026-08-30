import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/database.dart';
import '../../data/repositories/catalog_sync.dart';

/// Library filter/query state (PRD §40) — all free of API calls.
final libraryQueryProvider = StateProvider.autoDispose<String>((ref) => '');
final libraryBodyPartProvider = StateProvider.autoDispose<String?>((ref) => null);
final libraryEquipmentProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final libraryTargetProvider = StateProvider.autoDispose<String?>((ref) => null);
final libraryFavoritesOnlyProvider =
    StateProvider.autoDispose<bool>((ref) => false);

final libraryProvider = StreamProvider.autoDispose<List<ExerciseCacheRow>>(
    (ref) {
  final repo = ref.watch(exerciseCatalogRepositoryProvider);
  return repo.watchLibrary(
    query: ref.watch(libraryQueryProvider),
    bodyPart: ref.watch(libraryBodyPartProvider),
    equipment: ref.watch(libraryEquipmentProvider),
    target: ref.watch(libraryTargetProvider),
    favoritesOnly: ref.watch(libraryFavoritesOnlyProvider),
  );
});

AutoDisposeStreamProvider<List<String>> _distinct(
  String? Function(ExerciseCacheRow row) pick,
) {
  return AutoDisposeStreamProvider<List<String>>((ref) {
    final repo = ref.watch(exerciseCatalogRepositoryProvider);
    return repo.watchDistinctValues(pick);
  });
}

final bodyPartFilterProvider = _distinct((row) => row.bodyPart);
final equipmentFilterProvider = _distinct((row) => row.equipment);
final targetFilterProvider = _distinct((row) => row.target);

/// Detail of a single exercise, cache-first with API fallback.
final exerciseDetailProvider = FutureProvider.autoDispose
    .family<ExerciseCacheRow?, String>((ref, id) {
  return ref.watch(exerciseCatalogRepositoryProvider).getExercise(id);
});

/// Live favorite flag for one exercise.
final favoriteProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, id) {
  return ref.watch(exerciseCatalogRepositoryProvider).watchIsFavorite(id);
});
