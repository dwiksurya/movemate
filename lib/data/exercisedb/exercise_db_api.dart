import 'package:dio/dio.dart';

/// Raw catalog item from the ExerciseDB v2 API by AscendAPI (PLAN §4.3),
/// hosted on RapidAPI as "EDB with Videos and Images".
///
/// Parsing is tolerant of the compact list shape (id, name, media, muscle
/// arrays) and the full detail shape (instructions, tips, overview, video).
/// The app-level fields collapse the v2 arrays to their primary element
/// (e.g. [bodyParts].first) because the local cache and filters operate on
/// single values (PLAN §4.1).
class CatalogExercise {
  final String id;
  final String name;
  final String? bodyPart;
  final String? target;
  final String? equipment;
  final String? imageUrl;
  final String? videoUrl;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final String? tips;
  final String? overview;

  const CatalogExercise({
    required this.id,
    required this.name,
    required this.bodyPart,
    required this.target,
    required this.equipment,
    required this.imageUrl,
    required this.videoUrl,
    required this.secondaryMuscles,
    required this.instructions,
    required this.tips,
    required this.overview,
  });

  factory CatalogExercise.fromJson(Map<String, dynamic> json) {
    String? first(Object? arrayOrString) => switch (arrayOrString) {
          final List l when l.isNotEmpty => l.first.toString(),
          final String s => s,
          _ => null,
        };

    String? joinedTips(Object? raw) => switch (raw) {
          final List l => l.whereType<String>().join('\n'),
          final String s => s,
          _ => null,
        };

    return CatalogExercise(
      id: (json['exerciseId'] ?? json['id'])?.toString() ?? '',
      name: (json['name'] as String?) ?? '',
      bodyPart: first(json['bodyParts'] ?? json['bodyPart']),
      target:
          first(json['targetMuscles'] ?? json['targetMuscle'] ?? json['target']),
      equipment: first(json['equipments'] ?? json['equipment']),
      imageUrl: (json['imageUrl'] ?? json['gifUrl']) as String?,
      videoUrl: json['videoUrl'] as String?,
      secondaryMuscles: _stringList(json['secondaryMuscles']),
      instructions: _stringList(json['instructions']),
      tips: joinedTips(json['exerciseTips'] ?? json['tips']),
      overview: json['overview'] as String?,
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<String>().toList();
  }
}

/// One page of the cursor-paginated exercises list.
class CatalogPage {
  final List<CatalogExercise> items;
  final String? nextCursor;
  final bool hasNextPage;
  final int? total;

  const CatalogPage({
    required this.items,
    required this.nextCursor,
    required this.hasNextPage,
    required this.total,
  });

  static const empty =
      CatalogPage(items: [], nextCursor: null, hasNextPage: false, total: 0);
}

/// REST client for ExerciseDB v2 (AscendAPI) on RapidAPI (PLAN §4.3).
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
    String host = 'edb-with-videos-and-images-by-ascendapi.p.rapidapi.com',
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

  /// Fetches one page of the catalog. [after] continues from a cursor.
  /// String filters map to the API's server-side filters.
  Future<CatalogPage> listExercises({
    int? limit,
    String? after,
    String? name,
    String? bodyPart,
    String? equipment,
    String? target,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/v1/exercises',
      queryParameters: {
        'limit': ?limit,
        'after': ?after,
        'name': ?name,
        'bodyParts': ?bodyPart,
        'equipments': ?equipment,
        'targetMuscles': ?target,
      },
      options: _options,
    );
    return _pageFrom(res.data);
  }

  Future<CatalogExercise> getExercise(String id) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/api/v1/exercises/$id',
      options: _options,
    );
    final data = res.data?['data'];
    if (data is! Map) {
      throw StateError('Exercise $id not found in catalog');
    }
    return CatalogExercise.fromJson(Map<String, dynamic>.from(data));
  }

  CatalogPage _pageFrom(Map<String, dynamic>? body) {
    if (body == null) return CatalogPage.empty;
    final meta = (body['meta'] as Map?) ?? const {};
    final data = (body['data'] as List?) ?? const [];
    return CatalogPage(
      items: data
          .whereType<Map>()
          .map((e) => CatalogExercise.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      nextCursor: meta['nextCursor']?.toString(),
      hasNextPage: meta['hasNextPage'] == true,
      total: (meta['total'] as num?)?.toInt(),
    );
  }
}
