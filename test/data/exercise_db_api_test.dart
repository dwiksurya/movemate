import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/exercisedb/exercise_db_api.dart';

void main() {
  group('CatalogExercise.fromJson — tolerant parsing', () {
    test('parses the RapidAPI v1 shape', () {
      final e = CatalogExercise.fromJson({
        'id': '0001',
        'name': '3/4 Sit-Up',
        'bodyPart': 'waist',
        'target': 'abs',
        'equipment': 'bodyweight',
        'gifUrl': 'http://example.com/0001.gif',
        'secondaryMuscles': ['hips'],
        'instructions': ['Step one.', 'Step two.'],
      });

      expect(e.id, '0001');
      expect(e.name, '3/4 Sit-Up');
      expect(e.bodyPart, 'waist');
      expect(e.target, 'abs');
      expect(e.equipment, 'bodyweight');
      expect(e.gifUrl, 'http://example.com/0001.gif');
      expect(e.secondaryMuscles, ['hips']);
      expect(e.instructions, ['Step one.', 'Step two.']);
      expect(e.tips, isNull);
    });

    test('accepts targetMuscle and tips (newer API shape)', () {
      final e = CatalogExercise.fromJson({
        'exerciseId': '42',
        'name': 'Plank',
        'targetMuscle': 'abs',
        'equipment': 'bodyweight',
        'exerciseTips': 'Keep your core tight.',
        'instructions': [
          {'instructions': 'Hold the position.'}
        ],
      });

      expect(e.id, '42');
      expect(e.target, 'abs');
      expect(e.tips, 'Keep your core tight.');
      expect(e.instructions, ['Hold the position.']);
    });

    test('missing optional fields do not crash', () {
      final e = CatalogExercise.fromJson({'id': 7, 'name': 'Mystery'});
      expect(e.id, '7');
      expect(e.bodyPart, isNull);
      expect(e.instructions, isEmpty);
    });
  });
}
