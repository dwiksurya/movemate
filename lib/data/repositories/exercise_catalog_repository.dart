import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../db/database.dart';
import '../exercisedb/exercise_db_api.dart';

/// Reads and maintains the local `exercises_cache` mirror of ExerciseDB
/// (PLAN §4.3): sync, cache-first lookups, search/filter, favorites, and the
/// curated seed matching (PRD §45).
class ExerciseCatalogRepository {
  final AppDatabase db;
  final ExerciseDbApi api;

  ExerciseCatalogRepository({required this.db, required this.api});

  // ------------------------------------------------------------------ sync

  /// Downloads the full catalog into `exercises_cache`, following the API's
  /// cursor pagination. Idempotent: rows are replaced by id. Returns the
  /// number of exercises synced.
  Future<int> syncCatalog() async {
    final items = <CatalogExercise>[];
    String? cursor;
    var pages = 0;
    while (pages < 10) {
      final page = await api.listExercises(limit: 100, after: cursor);
      items.addAll(page.items);
      cursor = page.nextCursor;
      pages++;
      if (cursor == null || !page.hasNextPage) break;
    }
    if (items.isEmpty) return 0;

    await db.transaction(() async {
      await db.batch((b) {
        for (final e in items) {
          b.insert(db.exercisesCache, e.toCompanion(),
              mode: InsertMode.insertOrReplace);
        }
      });
      await _setMeta('catalog_synced_at', DateTime.now().toIso8601String());
    });
    return items.length;
  }

  Future<DateTime?> lastSyncedAt() async {
    final raw = await _meta('catalog_synced_at');
    return raw == null ? null : DateTime.tryParse(raw);
  }

  // --------------------------------------------------------------- lookups

  /// Cache-first detail; falls back to the API when the row is missing and a
  /// key is configured (PRD §46: exercises used by workouts should come from
  /// the cache). Returns null when the exercise is unavailable offline.
  Future<ExerciseCacheRow?> getExercise(String id) async {
    final row = await (db.select(db.exercisesCache)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row != null || !api.hasApiKey) return row;

    try {
      final fresh = await api.getExercise(id);
      await db.into(db.exercisesCache).insert(fresh.toCompanion(),
          mode: InsertMode.insertOrReplace);
    } on Exception {
      // Offline or rate-limited: serve whatever the cache has.
    }
    return (db.select(db.exercisesCache)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// Reactive library query used by the Exercises tab: free-text search on
  /// name plus structured filters, all served from the local cache so it is
  /// instant and works offline (PRD §40/§46).
  Stream<List<ExerciseCacheRow>> watchLibrary({
    String query = '',
    String? bodyPart,
    String? equipment,
    String? target,
    bool favoritesOnly = false,
  }) async* {
    final select = db.select(db.exercisesCache);

    final q = query.trim();
    if (q.isNotEmpty) {
      select.where((t) => t.name.like('%$q%'));
    }
    if (bodyPart != null) select.where((t) => t.bodyPart.equals(bodyPart));
    if (equipment != null) select.where((t) => t.equipment.equals(equipment));
    if (target != null) select.where((t) => t.target.equals(target));

    if (favoritesOnly) {
      final favs = await db.select(db.favorites).get();
      // Empty favorites would produce `IN ()` which matches nothing anyway,
      // but early-return keeps the query trivial.
      select.where((t) => t.id.isIn(favs.map((f) => f.exerciseDbId)));
    }

    select
      ..orderBy([(t) => OrderingTerm.asc(t.name)])
      ..limit(200);
    yield* select.watch();
  }

  /// Distinct values of one column, straight from the cache (no API calls).
  Stream<List<String>> watchDistinctValues(
      String? Function(ExerciseCacheRow row) pick) {
    return db.select(db.exercisesCache).watch().map((rows) {
      final values = <String>{};
      for (final row in rows) {
        final v = pick(row);
        if (v != null) values.add(v);
      }
      return values.toList()..sort();
    });
  }

  // ------------------------------------------------------------ favorites

  Stream<bool> watchIsFavorite(String exerciseDbId) {
    final select = db.select(db.favorites)
      ..where((t) => t.exerciseDbId.equals(exerciseDbId))
      ..limit(1);
    return select.watchSingleOrNull().map((row) => row != null);
  }

  /// Toggles a favorite and prefetches the full detail (incl. GIF) so the
  /// exercise stays available offline (PLAN §5 M1 item 5).
  Future<void> toggleFavorite(String exerciseDbId) async {
    final existing = await (db.select(db.favorites)
          ..where((t) => t.exerciseDbId.equals(exerciseDbId)))
        .getSingleOrNull();
    if (existing != null) {
      await (db.delete(db.favorites)
            ..where((t) => t.exerciseDbId.equals(exerciseDbId)))
          .go();
      return;
    }
    await db
        .into(db.favorites)
        .insert(FavoritesCompanion.insert(exerciseDbId: exerciseDbId));
    // Best effort: keep the detail hot in the cache; offline is fine.
    await getExercise(exerciseDbId);
  }

  // ------------------------------------------------------------- matching

  /// Backfills curated catalog IDs onto seeded workout exercises that are
  /// still unresolved (PLAN §4.2/§45). Returns how many were matched.
  Future<int> backfillSeedMatches(Map<String, String> nameToCatalogId) async {
    if (nameToCatalogId.isEmpty) return 0;

    final unresolved = await (db.select(db.workoutExercises)
          ..where((t) => t.exerciseDbId.isNull()))
        .get();

    var matched = 0;
    for (final row in unresolved) {
      final id = nameToCatalogId[row.name.toLowerCase().trim()];
      if (id == null) continue;
      await (db.update(db.workoutExercises)..where((t) => t.id.equals(row.id)))
          .write(WorkoutExercisesCompanion(
        exerciseDbId: Value(id),
        unresolved: const Value(false),
      ));
      matched++;
    }
    return matched;
  }

  /// Asset-based variant: the curated map lives in
  /// `assets/seed/exercise_matches.json` (verified manually, PRD §45).
  Future<int> backfillSeedMatchesFromAssets() async {
    final raw =
        await rootBundle.loadString('assets/seed/exercise_matches.json');
    final map = (jsonDecode(raw) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k.toLowerCase(), v as String));
    return backfillSeedMatches(map);
  }

  // ----------------------------------------------------------------- meta

  Future<String?> _meta(String key) async {
    final row = await (db.select(db.appMeta)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> _setMeta(String key, String value) async {
    await db.into(db.appMeta).insertOnConflictUpdate(
          AppMetaCompanion.insert(key: key, value: value),
        );
  }
}

extension on CatalogExercise {
  ExercisesCacheCompanion toCompanion() => ExercisesCacheCompanion.insert(
        id: id,
        name: name,
        bodyPart: Value(bodyPart),
        target: Value(target),
        equipment: Value(equipment),
        imageUrl: Value(imageUrl),
        videoUrl: Value(videoUrl),
        instructions:
            Value(instructions.isEmpty ? null : instructions.join('\n')),
        secondaryMuscles: Value(
            secondaryMuscles.isEmpty ? null : jsonEncode(secondaryMuscles)),
        tips: Value(tips),
        overview: Value(overview),
        fetchedAt: DateTime.now(),
      );
}
