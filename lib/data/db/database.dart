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
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );
}

LazyDatabase _openConnection() => LazyDatabase(() async {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'movemate.sqlite3'));
      return NativeDatabase.createInBackground(file);
    });
