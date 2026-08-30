import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/model/models.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Workouts,
    ScheduleSlots,
    WorkoutExercises,
    Sessions,
    SetResults,
    ExercisesCache,
    Favorites,
    AppSettings,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// In-memory database for unit tests.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        // v2: exercises_cache switched to the ExerciseDB v2 media columns.
        // The table is a pure cache with no user data, so v1 installs simply
        // get a fresh one.
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.deleteTable('exercises_cache');
            await m.createTable(exercisesCache);
          }
        },
      );
}

LazyDatabase _openConnection() => LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'movemate.sqlite3'));
      return NativeDatabase.createInBackground(file);
    });
