import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/db/database.dart';
import 'package:movemate/data/exercisedb/exercise_db_api.dart';
import 'package:movemate/data/repositories/exercise_catalog_repository.dart';
import 'package:movemate/data/seed/seed_loader.dart';

class FakeCatalogApi implements ExerciseDbApi {
  final List<CatalogExercise> items;
  final List<String> requestedDetailIds = [];

  FakeCatalogApi(this.items);

  @override
  bool get hasApiKey => true;

  @override
  Future<List<CatalogExercise>> listExercises({
    int? limit,
    int? offset,
    String? name,
    String? bodyPart,
    String? equipment,
    String? target,
  }) async =>
      items;

  @override
  Future<CatalogExercise> getExercise(String id) async {
    requestedDetailIds.add(id);
    return items.firstWhere((e) => e.id == id);
  }

  @override
  Future<List<String>> bodyPartList() async => const [];

  @override
  Future<List<String>> equipmentList() async => const [];

  @override
  Future<List<String>> targetList() async => const [];
}

CatalogExercise _item(String id, String name,
    {String? bodyPart = 'waist', String? target = 'abs', String? equipment}) {
  return CatalogExercise(
    id: id,
    name: name,
    bodyPart: bodyPart,
    target: target,
    equipment: equipment ?? 'bodyweight',
    gifUrl: 'http://example.com/$id.gif',
    secondaryMuscles: const [],
    instructions: const ['Do the thing.'],
    tips: null,
  );
}

Future<void> _insertCacheRow(
  AppDatabase db, {
  required String id,
  required String name,
  required String bodyPart,
}) {
  return db.into(db.exercisesCache).insert(
        ExercisesCacheCompanion.insert(
          id: id,
          name: name,
          bodyPart: Value(bodyPart),
          fetchedAt: DateTime.now(),
        ),
      );
}

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('ExerciseCatalogRepository.syncCatalog', () {
    test('upserts the catalog and stamps the sync time', () async {
      final repo = ExerciseCatalogRepository(
        db: db,
        api: FakeCatalogApi([_item('1', 'Alpha'), _item('2', 'Beta')]),
      );

      expect(await repo.syncCatalog(), 2);
      expect((await repo.lastSyncedAt()), isNotNull);
      expect((await db.select(db.exercisesCache).get()).length, 2);

      // A second sync replaces rows instead of duplicating them.
      final updated = _item('1', 'Alpha v2');
      final repo2 = ExerciseCatalogRepository(
        db: db,
        api: FakeCatalogApi([updated, _item('2', 'Beta'), _item('3', 'Gamma')]),
      );
      expect(await repo2.syncCatalog(), 3);
      final rows = await db.select(db.exercisesCache).get();
      expect(rows.length, 3);
      expect(rows.firstWhere((r) => r.id == '1').name, 'Alpha v2');
    });
  });

  group('ExerciseCatalogRepository.watchLibrary', () {
    late ExerciseCatalogRepository repo;

    setUp(() async {
      repo = ExerciseCatalogRepository(db: db, api: FakeCatalogApi(const []));
      await _insertCacheRow(db, id: '1', name: 'Alpha squat', bodyPart: 'legs');
      await _insertCacheRow(db, id: '2', name: 'Beta curl', bodyPart: 'arms');
      await _insertCacheRow(db, id: '3', name: 'Gamma squat', bodyPart: 'legs');
    });

    test('free-text search on name', () async {
      final rows =
          await repo.watchLibrary(query: 'squat').first;
      expect(rows.map((r) => r.name), ['Alpha squat', 'Gamma squat']);
    });

    test('body part filter', () async {
      final rows = await repo.watchLibrary(bodyPart: 'arms').first;
      expect(rows.map((r) => r.name), ['Beta curl']);
    });

    test('favoritesOnly narrows to favorited exercises', () async {
      await repo.toggleFavorite('2');
      final rows = await repo.watchLibrary(favoritesOnly: true).first;
      expect(rows.map((r) => r.name), ['Beta curl']);
    });

    test('distinct filter values come from the cache', () async {
      final values =
          await repo.watchDistinctValues((row) => row.bodyPart).first;
      expect(values, ['arms', 'legs']);
    });
  });

  group('ExerciseCatalogRepository.toggleFavorite', () {
    test('adds, prefetches detail, then removes', () async {
      final api = FakeCatalogApi([_item('2', 'Beta curl')]);
      final repo = ExerciseCatalogRepository(db: db, api: api);

      await repo.toggleFavorite('2');
      expect(api.requestedDetailIds, ['2']); // offline prefetch ran
      expect((await db.select(db.favorites).get()).length, 1);

      await repo.toggleFavorite('2');
      expect(await db.select(db.favorites).get(), isEmpty);
    });
  });

  group('ExerciseCatalogRepository.backfillSeedMatches', () {
    test('fills curated ids for unresolved seed exercises', () async {
      const seedJson = '''
      {
        "workouts": [
          {
            "name": "Full Body A",
            "weekday": 1,
            "exercises": [
              {"name": "Plank", "mode": "duration", "sets": 2,
               "durationSec": 30, "restSec": 30},
              {"name": "Squat", "mode": "reps", "sets": 3, "reps": 10,
               "restSec": 60}
            ]
          }
        ]
      }
      ''';
      await SeedLoader.seedFromString(db, seedJson);

      final repo = ExerciseCatalogRepository(db: db, api: FakeCatalogApi([]));
      final matched = await repo
          .backfillSeedMatches({'plank': 'cat-9000'});

      expect(matched, 1);
      final rows = await db.select(db.workoutExercises).get();
      final plank = rows.firstWhere((r) => r.name == 'Plank');
      expect(plank.exerciseDbId, 'cat-9000');
      expect(plank.unresolved, isFalse);
      expect(rows.firstWhere((r) => r.name == 'Squat').unresolved, isTrue);
    });
  });
}
