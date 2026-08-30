import 'package:dio/dio.dart';

/// Raw catalog item from ExerciseDB (PLAN §4.3).
///
/// Parsing is tolerant: v1 on RapidAPI and v2 on AscendAPI differ slightly
/// (e.g. `target` vs `targetMuscle`, tips present or not), and this app only
/// relies on the fields below.
class CatalogExercise {
  final String id;
  final String name;
  final String? bodyPart;
  final String? target;
  final String? equipment;
  final String? gifUrl;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final String? tips;

  const CatalogExercise({
    required this.id,
    required this.name,
    required this.bodyPart,
    required this.target,
    required this.equipment,
    required this.gifUrl,
    required this.secondaryMuscles,
    required this.instructions,
    required this.tips,
  });

  factory CatalogExercise.fromJson(Map<String, dynamic> json) {
    String? str(String a, String b) =>
        (json[a] ?? json[b]) as String?;

    return CatalogExercise(
      id: (json['id'] ?? json['exerciseId'])?.toString() ?? '',
      name: (json['name'] as String?) ?? '',
      bodyPart: str('bodyPart', 'bodyParts'),
      target: str('target', 'targetMuscle'),
      equipment: json['equipment'] as String?,
      gifUrl: json['gifUrl'] as String?,
      secondaryMuscles: _stringList(json['secondaryMuscles']),
      instructions: _stringList(json['instructions']),
      tips: str('exerciseTips', 'tips'),
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e is String ? e : (e is Map ? e['instructions']?.toString() : null))
        .whereType<String>()
        .toList();
  }
}

/// REST client for the ExerciseDB catalog on RapidAPI (PLAN §2.4/§4.3).
///
/// The API key comes from `--dart-define=EXERCISEDB_API_KEY=…` so it never
/// lands in source control.
class ExerciseDbApi {
  final Dio _dio;
  final String _apiKey;
  final String _host;

  ExerciseDbApi({
    Dio? dio,
    String? apiKey,
    String host = 'exercisedb.p.rapidapi.com',
  })  : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://$host',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
            )),
        _apiKey =
            apiKey ?? const String.fromEnvironment('EXERCISEDB_API_KEY'),
        _host = host;

  bool get hasApiKey => _apiKey.isNotEmpty;

  Options get _options {
    final headers = <String, String>{'X-RapidAPI-Host': _host};
    if (_apiKey.isNotEmpty) headers['X-RapidAPI-Key'] = _apiKey;
    return Options(headers: headers);
  }

  /// Fetches catalog exercises. [limit]/[offset] paginate; the string filters
  /// map to ExerciseDB's server-side filters.
  Future<List<CatalogExercise>> listExercises({
    int? limit,
    int? offset,
    String? name,
    String? bodyPart,
    String? equipment,
    String? target,
  }) async {
    final res = await _dio.get<dynamic>(
      '/exercises',
      queryParameters: {'limit': ?limit, 'offset': ?offset, 'name': ?name, 'bodyPart': ?bodyPart, 'equipment': ?equipment, 'target': ?target},
      options: _options,
    );
    return _extractList(res.data);
  }

  Future<CatalogExercise> getExercise(String id) async {
    final res = await _dio.get<dynamic>('/exercises/exercise/$id',
        options: _options);
    final one = _extractList(res.data);
    if (one.isEmpty) {
      throw StateError('Exercise $id not found in catalog');
    }
    return one.first;
  }

  Future<List<String>> _listValues(String path) async {
    final res = await _dio.get<dynamic>(path, options: _options);
    final Object? data = res.data;
    final List? raw = switch (data) {
      final List l => l,
      final Map m => m.values.whereType<List>().expand((e) => e).toList(),
      _ => null,
    };
    return raw?.map((e) => e.toString()).toList() ?? const [];
  }

  Future<List<String>> bodyPartList() => _listValues('/exercises/bodyPartList');
  Future<List<String>> equipmentList() => _listValues('/exercises/equipmentList');
  Future<List<String>> targetList() => _listValues('/exercises/targetList');

  /// v1 returns a bare JSON array; some plans/wrappers return
  /// `{"exercises": [...]}`. Accept both.
  static List<CatalogExercise> _extractList(Object? data) {
    final raw = data is Map
        ? (data['exercises'] ?? data['data']) as List?
        : data as List?;
    if (raw == null) return const [];
    return raw
        .whereType<Map>()
        .map((e) => CatalogExercise.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
