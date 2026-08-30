import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../exercisedb/exercise_db_api.dart';
import 'exercise_catalog_repository.dart';
import 'providers.dart';

final exerciseDbApiProvider = Provider<ExerciseDbApi>((ref) => ExerciseDbApi());

final exerciseCatalogRepositoryProvider =
    Provider<ExerciseCatalogRepository>((ref) {
  return ExerciseCatalogRepository(
    db: ref.watch(appDatabaseProvider),
    api: ref.watch(exerciseDbApiProvider),
  );
});

/// State of the catalog sync shown in the Exercises tab.
class CatalogSyncState {
  final bool syncing;
  final int? catalogSize;
  final String? error;

  const CatalogSyncState({this.syncing = false, this.catalogSize, this.error});

  const CatalogSyncState.syncing() : this(syncing: true);

  const CatalogSyncState.done(int count)
      : this(catalogSize: count);

  const CatalogSyncState.failed(String message) : this(error: message);
}

class CatalogSyncController extends Notifier<CatalogSyncState> {
  @override
  CatalogSyncState build() => const CatalogSyncState();

  /// Downloads the catalog, then backfills curated seed matches (PLAN §4.2).
  Future<void> sync() async {
    if (state.syncing) return;
    state = const CatalogSyncState.syncing();
    try {
      final repo = ref.read(exerciseCatalogRepositoryProvider);
      final count = await repo.syncCatalog();
      await repo.backfillSeedMatchesFromAssets();
      state = CatalogSyncState.done(count);
    } catch (e) {
      state = CatalogSyncState.failed(e.toString());
    }
  }

  /// Triggers a sync once if the catalog was never downloaded, then keeps
  /// the curated seed matches up to date (PLAN §4.2 — cheap and idempotent).
  Future<void> ensureReady() async {
    final repo = ref.read(exerciseCatalogRepositoryProvider);
    if (await repo.lastSyncedAt() == null) {
      await sync();
      return; // sync() already backfills.
    }
    await repo.backfillSeedMatchesFromAssets();
  }
}

final catalogSyncProvider =
    NotifierProvider<CatalogSyncController, CatalogSyncState>(
        CatalogSyncController.new);
