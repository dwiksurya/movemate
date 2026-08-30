import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/db/database.dart';
import 'package:movemate/data/repositories/providers.dart';
import 'package:movemate/data/repositories/settings_repository.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository repo;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = SettingsRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('watchAll starts empty and reflects upserts', () async {
    expect(await repo.watchAll().first, isEmpty);

    await repo.setBool(SettingsRepository.prepEnabledKey, false);
    await repo.setInt(SettingsRepository.prepSecondsKey, 10);

    final map = await repo.watchAll().first;
    expect(map[SettingsRepository.prepEnabledKey], '0');
    expect(map[SettingsRepository.prepSecondsKey], '10');

    // Upsert overwrites instead of duplicating the key.
    await repo.setBool(SettingsRepository.prepEnabledKey, true);
    final rows = await db.select(db.appSettings).get();
    expect(rows.where((r) => r.key == SettingsRepository.prepEnabledKey).length,
        1);
    expect(
        (await repo.watchAll().first)[SettingsRepository.prepEnabledKey], '1');
  });

  group('playerSettingsProvider parsing', () {
    test('defaults: countdown, sound, vibration ON; prep 5s (PRD §26)', () {
      final s = parsePlayerSettings(const {});
      expect(s.prepEnabled, isTrue);
      expect(s.prepSeconds, 5);
      expect(s.soundEnabled, isTrue);
      expect(s.vibrationEnabled, isTrue);
    });

    test('stored values override defaults', () {
      final s = parsePlayerSettings(const {
        SettingsRepository.prepEnabledKey: '0',
        SettingsRepository.prepSecondsKey: '10',
        SettingsRepository.soundEnabledKey: '0',
        SettingsRepository.vibrationEnabledKey: '0',
      });
      expect(s.prepEnabled, isFalse);
      expect(s.prepSeconds, 10);
      expect(s.soundEnabled, isFalse);
      expect(s.vibrationEnabled, isFalse);
    });
  });
}
