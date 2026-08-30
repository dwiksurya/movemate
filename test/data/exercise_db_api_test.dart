import 'package:flutter_test/flutter_test.dart';
import 'package:movemate/data/exercisedb/exercise_db_api.dart';

void main() {
  group('CatalogExercise.fromJson — v2 parsing', () {
    test('parses the compact list shape (arrays → primary element)', () {
      final e = CatalogExercise.fromJson({
        'exerciseId': 'exr_41n2ha5iPFpN3hEJ',
        'name': 'Bridge - Mountain Climber',
        'imageUrl': 'https://cdn.exercisedb.dev/media/w/images/EsVOYBdhDN.jpg',
        'equipments': ['BODY WEIGHT'],
        'bodyParts': ['WAIST'],
        'targetMuscles': ['OBLIQUES'],
        'secondaryMuscles': ['QUADRICEPS', 'PECTINEUS'],
      });

      expect(e.id, 'exr_41n2ha5iPFpN3hEJ');
      expect(e.name, 'Bridge - Mountain Climber');
      expect(e.bodyPart, 'WAIST');
      expect(e.target, 'OBLIQUES');
      expect(e.equipment, 'BODY WEIGHT');
      expect(e.imageUrl,
          'https://cdn.exercisedb.dev/media/w/images/EsVOYBdhDN.jpg');
      expect(e.videoUrl, isNull);
      expect(e.secondaryMuscles, ['QUADRICEPS', 'PECTINEUS']);
      expect(e.instructions, isEmpty);
    });

    test('parses the full detail shape (video, tips array, overview)', () {
      final e = CatalogExercise.fromJson({
        'exerciseId': 'exr_abc',
        'name': 'Plank',
        'imageUrl': 'https://cdn.example.com/plank.jpg',
        'videoUrl': 'https://cdn.example.com/plank.mp4',
        'equipments': ['BODY WEIGHT'],
        'bodyParts': ['WAIST'],
        'targetMuscles': ['ABS'],
        'instructions': ['Step one.', 'Step two.'],
        'exerciseTips': ['Keep your core tight.', 'Breathe.'],
        'overview': 'A classic core exercise.',
      });

      expect(e.videoUrl, 'https://cdn.example.com/plank.mp4');
      expect(e.instructions, ['Step one.', 'Step two.']);
      expect(e.tips, 'Keep your core tight.\nBreathe.');
      expect(e.overview, 'A classic core exercise.');
    });

    test('missing optional fields do not crash', () {
      final e = CatalogExercise.fromJson({'exerciseId': 7, 'name': 'Mystery'});
      expect(e.id, '7');
      expect(e.bodyPart, isNull);
      expect(e.instructions, isEmpty);
      expect(e.tips, isNull);
    });
  });
}
