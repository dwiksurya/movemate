import 'package:drift/drift.dart';

import '../../domain/model/models.dart';

// Schema per PLAN §4.1 (concretization of PRD §41).

@DataClassName('WorkoutRow')
class Workouts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get description => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isTemplate => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Separate table so one workout can be moved/added across days (PLAN §4.1).
@DataClassName('ScheduleSlotRow')
class ScheduleSlots extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId => text().references(Workouts, #id)();

  /// 1 = Monday .. 7 = Sunday (matches DateTime.weekday).
  IntColumn get weekday => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('WorkoutExerciseRow')
class WorkoutExercises extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId => text().references(Workouts, #id)();

  /// FK into the ExerciseDB cache; null while unresolved (PLAN §4.2).
  TextColumn get exerciseDbId => text().nullable()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer()();
  IntColumn get sets => integer()();
  IntColumn get mode => intEnum<WorkoutMode>()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSec => integer().nullable()();
  IntColumn get restSec => integer()();
  BoolColumn get unresolved => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SessionRow')
class Sessions extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId => text().references(Workouts, #id)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get durationSec => integer().nullable()();
  IntColumn get status => intEnum<SessionStatus>()();
  IntColumn get rating => integer().nullable()();
  TextColumn get notes => text().nullable()();

  // Resume snapshot (PLAN §3.4): lets a killed app continue the workout.
  IntColumn get currentStepIndex => integer().nullable()();
  IntColumn get currentStepRemainingMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SetResultRow')
class SetResults extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text().references(Sessions, #id)();
  TextColumn get workoutExerciseId =>
      text().references(WorkoutExercises, #id)();
  IntColumn get setNumber => integer()();
  IntColumn get side => intEnum<Side>()();
  IntColumn get reps => integer().nullable()();
  IntColumn get durationSec => integer().nullable()();
  RealColumn get weight => real().nullable()();
  BoolColumn get completed => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Mirror of the ExerciseDB v2 catalog used for offline rendering (PRD §46).
/// Populated by the M1 sync.
@DataClassName('ExerciseCacheRow')
class ExercisesCache extends Table {
  TextColumn get id => text()(); // ExerciseDB id (exr_…)
  TextColumn get name => text()();
  TextColumn get bodyPart => text().nullable()(); // bodyParts.first
  TextColumn get target => text().nullable()(); // targetMuscles.first
  TextColumn get equipment => text().nullable()(); // equipments.first
  TextColumn get imageUrl => text().nullable()();
  TextColumn get videoUrl => text().nullable()();
  TextColumn get instructions => text().nullable()(); // newline-separated
  TextColumn get secondaryMuscles => text().nullable()(); // JSON list
  TextColumn get tips => text().nullable()();
  TextColumn get overview => text().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('FavoriteRow')
class Favorites extends Table {
  TextColumn get exerciseDbId => text()();

  @override
  Set<Column> get primaryKey => {exerciseDbId};
}

/// User preferences (sound, vibration, countdown, reminders — PRD §26, §36).
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Internal one-time flags, e.g. [defaultSeededKey] (PRD §43: never re-seed).
@DataClassName('AppMetaRow')
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

const defaultSeededKey = 'default_seeded';
