import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Typed client for the Laravel `/api/v1` contract. Base URL is injected at build
/// time for local device testing; production should use an HTTPS origin.
class ApiClient {
  ApiClient({Dio? dio, String? baseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl:
                  baseUrl ??
                  const String.fromEnvironment(
                    'PRAYVOTION_API_BASE',
                    defaultValue: 'http://127.0.0.1:8000/api/v1',
                  ),
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              headers: const {'Accept': 'application/json'},
            ),
          );

  final Dio _dio;
  String? _token;
  static const _tokenKey = 'prayvotion_api_token';
  static const _storage = FlutterSecureStorage();

  String get baseUrl => _dio.options.baseUrl;

  /// Auth secrets live in secure storage, never SQLite/SharedPreferences (plan §5.9).
  Future<void> loadToken() async {
    _token = await _storage.read(key: _tokenKey);
    _applyToken();
  }

  void _applyToken() {
    if (_token != null && _token!.isNotEmpty) {
      _dio.options.headers['Authorization'] = 'Bearer $_token';
    } else {
      _dio.options.headers.remove('Authorization');
    }
  }

  Future<void> saveToken(String? token) async {
    _token = token;
    _applyToken();
    if (token == null) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token);
    }
  }

  /// Synchronous session check (token loaded at bootstrap via [loadToken]).
  bool get hasToken => _token != null && _token!.isNotEmpty;

  String? get token => _token;

  Future<bool> get isAuthenticated async => hasToken;

  Future<T> _get<T>(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<T>(path, queryParameters: query);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        _serverMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
  }

  Future<T> _post<T>(String path, Object body) async {
    try {
      final response = await _dio.post<T>(path, data: body);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        _serverMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
  }

  Future<T> _put<T>(String path, Object body) async {
    try {
      final response = await _dio.put<T>(path, data: body);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        _serverMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
  }

  Future<T> _patch<T>(String path, Object body) async {
    try {
      final response = await _dio.patch<T>(path, data: body);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        _serverMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
  }

  Future<T> _delete<T>(String path) async {
    try {
      final response = await _dio.delete<T>(path);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        _serverMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
  }

  /// Laravel `{message, errors}` envelope → a single readable line.
  String _serverMessage(DioException error) {
    final data = error.response?.data;
    if (data is Map) {
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) return first.first.toString();
      }
      final message = data['message']?.toString();
      if (message != null && message.isNotEmpty) return message;
    }
    if (error.response?.statusCode == 401) {
      return 'Please sign in to continue.';
    }
    return _networkMessage(error);
  }

  String _networkMessage(DioException error) => switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.connectionError =>
      'Cannot reach the server (${_dio.options.baseUrl}). Check the host IP and that the server is running.',
    _ => 'Request failed (${error.message}).',
  };

  Future<Map<String, dynamic>> health() =>
      _get<Map<String, dynamic>>('/health').then((v) => v);

  Future<Map<String, dynamic>> _authenticate(
    String path,
    Map<String, dynamic> body,
  ) async {
    final data = await _post<Map<String, dynamic>>(path, body);
    final token = (data['data'] as Map?)?['token'] as String?;
    await saveToken(token);
    return data;
  }

  /// Returns the full envelope; callers read `data.user` / `data.token`.
  Future<Map<String, dynamic>> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  /// Register mirrors `RegisterRequest`: password confirmation is required.
  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) => _authenticate('/auth/register', {
    'name': name,
    'email': email,
    'password': password,
    'password_confirmation': password,
  });

  Future<List<dynamic>> timeline({
    int page = 1,
    int limit = 30,
    String? category,
  }) async {
    final data = await _get<Map<String, dynamic>>(
      '/timeline',
      query: {'page': page, 'limit': limit, 'category': ?category},
    );
    return _listFromEnvelope(data['data']);
  }

  Future<Map<String, dynamic>> post(String id) => _get<Map<String, dynamic>>(
    '/posts/$id',
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> devotional(String id) =>
      _get<Map<String, dynamic>>(
        '/devotionals/$id',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<List<dynamic>> home({int page = 1, int limit = 20}) async {
    final data = await _get<Map<String, dynamic>>(
      '/home',
      query: {'page': page, 'limit': limit},
    );
    return (data['data'] as List?) ?? const [];
  }

  Future<List<dynamic>> search(String query, {String scope = 'all'}) async {
    final data = await _get<Map<String, dynamic>>(
      '/search',
      query: {'q': query, 'scope': scope, 'limit': 20},
    );
    return (data['data'] as List?) ?? const [];
  }

  Future<Map<String, dynamic>> media(String id) => _get<Map<String, dynamic>>(
    '/media/$id',
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>?> transcriptWindow(
    String id, {
    int fromMs = 0,
    int toMs = 45000,
  }) async {
    final data = await _get<Map<String, dynamic>>(
      '/media/$id/transcript',
      query: {'from_ms': fromMs, 'to_ms': toMs},
    );
    return (data['data'] as Map?)?.cast<String, dynamic>();
  }

  /// Short-lived signed download descriptor (auth required, published media only).
  Future<Map<String, dynamic>> downloadDescriptor(
    String id, {
    String mode = 'audio',
    bool dataSaver = false,
  }) => _get<Map<String, dynamic>>(
    '/media/$id/download',
    // Laravel validates boolean query flags as 1/0, not "true"/"false".
    query: {'mode': mode, 'data_saver': dataSaver ? 1 : 0},
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? const {});

  Future<Map<String, dynamic>?> playback(String id) async {
    try {
      final data = await _get<Map<String, dynamic>>('/media/$id/playback');
      return (data['data'] as Map?)?.cast<String, dynamic>();
    } on ApiException {
      return null; // unavailable/processing
    }
  }

  Future<Map<String, dynamic>> me() => _get<Map<String, dynamic>>(
    '/me',
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<void> logout() async {
    try {
      await _post('/auth/logout', const {});
    } finally {
      await saveToken(null);
    }
  }

  // --- catalogue / people ---
  Future<List<dynamic>> catalogue(String type, {String? q}) =>
      _get<Map<String, dynamic>>(
        '/catalogue/$type',
        query: q == null || q.isEmpty ? null : {'q': q},
      ).then((v) => _listFromEnvelope(v['data']));

  Future<Map<String, dynamic>> catalogueOne(String type, String id) =>
      _get<Map<String, dynamic>>(
        '/catalogue/$type/$id',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  /// Canonical minister profile: media (with track role/order), featured
  /// events, and church teams — everything linked to one person.
  Future<Map<String, dynamic>> ministerProfile(String id) =>
      _get<Map<String, dynamic>>(
        '/catalogue/artists/$id/profile',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  // --- library ---
  Future<List<dynamic>> playlists() => _get<Map<String, dynamic>>(
    '/playlists',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<Map<String, dynamic>> playlist(String id) =>
      _get<Map<String, dynamic>>(
        '/playlists/$id',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<void> deletePlaylist(String id) => _delete('/playlists/$id');

  Future<void> removePlaylistItem(String playlistId, String itemId) =>
      _delete('/playlists/$playlistId/items/$itemId');

  Future<void> recordPlay(
    String mediaId,
    int positionMs, {
    bool completed = false,
    String source = 'mobile',
  }) => _post('/library/history', {
    'media_id': mediaId,
    'position_ms': positionMs,
    'completed': completed,
    'source': source,
  });

  Future<Map<String, dynamic>> addPlaylistItem(
    String playlistId,
    String mediaId,
  ) => _post<Map<String, dynamic>>('/playlists/$playlistId/items', {
    'media_id': mediaId,
  }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> createPlaylist(String title) =>
      _post<Map<String, dynamic>>('/playlists', {
        'title': title,
      }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<List<dynamic>> likes() => _get<Map<String, dynamic>>(
    '/library/likes',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<void> like(String mediaId) =>
      _post('/library/likes', {'media_id': mediaId});

  Future<void> unlike(String mediaId) => _delete('/library/likes/$mediaId');

  // --- engagement: likes + view counts for media/event/post/devotional ---
  Future<Map<String, dynamic>> toggleContentLike(String type, String id) =>
      _post<Map<String, dynamic>>(
        '/engagement/$type/$id/like',
        const {},
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? const {});

  Future<Map<String, dynamic>> recordContentView(String type, String id) =>
      _post<Map<String, dynamic>>(
        '/engagement/$type/$id/view',
        const {},
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? const {});

  Future<List<dynamic>> follows() => _get<Map<String, dynamic>>(
    '/library/follows',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<void> follow(String type, String entityId) =>
      _post('/library/follows', {'type': type, 'entity_id': entityId});

  Future<void> unfollow(String type, String entityId) =>
      _delete('/library/follows/$type/$entityId');

  Future<List<dynamic>> history() => _get<Map<String, dynamic>>(
    '/library/history',
  ).then((v) => _listFromEnvelope(v['data']));

  /// Normalises both `{data: [...]}` and Laravel paginator `{data: {data: [...]}}`.
  List<dynamic> _listFromEnvelope(Object? value) {
    if (value is List) return value;
    if (value is Map) {
      final inner = value['data'];
      if (inner is List) return inner;
    }
    return const [];
  }

  Future<void> clearHistory() => _delete('/library/history');

  Future<List<dynamic>> allCategories() async {
    final data = await _get<Map<String, dynamic>>('/categories');
    return _listFromEnvelope(data['data']);
  }

  Future<List<dynamic>> attendingEvents() => _get<Map<String, dynamic>>(
    '/events/attending',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<Map<String, dynamic>> eventAttendance(String id) =>
      _get<Map<String, dynamic>>(
        '/events/$id/attendance',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> joinEvent(
    String id, {
    String status = 'going',
  }) => _post<Map<String, dynamic>>('/events/$id/attendance', {
    'status': status,
  }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> leaveEvent(String id) =>
      _delete<Map<String, dynamic>>('/events/$id/attendance');

  Future<Map<String, dynamic>> event(String id) => _get<Map<String, dynamic>>(
    '/events/$id',
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<List<dynamic>> categories(String type, String id) async {
    final data = await _get<Map<String, dynamic>>(
      '/categories',
      query: {'type': type, 'id': id},
    );
    return _listFromEnvelope(data['data']);
  }

  // --- comments (public read, authenticated write) ---
  Future<List<dynamic>> comments(String type, String id, {int page = 1}) async {
    final data = await _get<Map<String, dynamic>>(
      '/comments',
      query: {'type': type, 'id': id, 'page': page},
    );
    return _listFromEnvelope(data['data']);
  }

  Future<List<dynamic>> commentReplies(String commentId) async {
    final data = await _get<Map<String, dynamic>>(
      '/comments/$commentId/replies',
    );
    return _listFromEnvelope(data['data']);
  }

  Future<Map<String, dynamic>> setReaction(String commentId, String reaction) =>
      _post<Map<String, dynamic>>('/comments/$commentId/reactions', {
        'reaction': reaction,
      }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> removeReaction(String commentId) =>
      _delete<Map<String, dynamic>>('/comments/$commentId/reactions');

  Future<Map<String, dynamic>> addComment(
    String type,
    String id,
    String body, {
    String? parentId,
  }) => _post<Map<String, dynamic>>('/comments', {
    'type': type,
    'id': id,
    'body': body,
    'parent_id': ?parentId,
  }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  // --- uploads & submissions (Profile > My Uploads) ---
  Future<List<dynamic>> uploads() => _get<Map<String, dynamic>>(
    '/uploads',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<Map<String, dynamic>> createUpload({
    required String idempotencyKey,
    required String type,
    required String filename,
    required String mime,
    required int size,
    String? checksum,
  }) => _post<Map<String, dynamic>>('/uploads', {
    'idempotency_key': idempotencyKey,
    'type': type,
    'original_filename': filename,
    'mime': mime,
    'size': size,
    'checksum': ?checksum,
  }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> uploadState(String id) =>
      _get<Map<String, dynamic>>(
        '/uploads/$id/state',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<int, String>> signUploadParts(
    String id, {
    int from = 1,
    int count = 1,
  }) async {
    final data = await _post<Map<String, dynamic>>('/uploads/$id/sign', {
      'from_part': from,
      'count': count,
    });
    return ((data['data']?['part_urls'] as Map?) ?? const {}).map(
      (key, value) => MapEntry(int.parse(key.toString()), value.toString()),
    );
  }

  Future<Map<String, dynamic>> completeUpload(
    String id,
    List<Map<String, dynamic>> parts,
  ) => _post<Map<String, dynamic>>('/uploads/$id/complete', {
    'parts': parts,
  }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<void> cancelUpload(String id) => _delete('/uploads/$id');

  Future<Map<String, dynamic>> processUpload(String id) =>
      _post<Map<String, dynamic>>(
        '/uploads/$id/process',
        const {},
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? const {});

  Future<Map<String, dynamic>> mediaCascade(String mediaId) =>
      _get<Map<String, dynamic>>(
        '/media/$mediaId/cascade',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<List<dynamic>> myMedia() => _get<Map<String, dynamic>>(
    '/me/media',
  ).then((v) => _listFromEnvelope(v['data']));

  /// Create a catalogue minister (requires manage.catalogue server-side;
  /// regular uploaders propose new people as unlinked draft candidates).
  Future<Map<String, dynamic>> createArtist(String name) =>
      _post<Map<String, dynamic>>('/catalogue/artists', {
        'name': name,
      }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<void> setMediaArtistsOrder(
    String mediaId,
    List<Map<String, dynamic>> people,
  ) => _put('/media/$mediaId/artists/order', {'people': people});

  Future<List<dynamic>> submissions() => _get<Map<String, dynamic>>(
    '/submissions',
  ).then((v) => _listFromEnvelope(v['data']));

  Future<Map<String, dynamic>> submission(String id) =>
      _get<Map<String, dynamic>>(
        '/submissions/$id',
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> createSubmission(String mediaId) =>
      _post<Map<String, dynamic>>('/submissions', {
        'media_id': mediaId,
      }).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> updateSubmission(
    String id,
    Map<String, dynamic> body,
  ) => _patch<Map<String, dynamic>>(
    '/submissions/$id',
    body,
  ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> submitSubmission(String id) =>
      _post<Map<String, dynamic>>(
        '/submissions/$id/submit',
        const {},
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);

  Future<Map<String, dynamic>> withdrawSubmission(String id) =>
      _post<Map<String, dynamic>>(
        '/submissions/$id/withdraw',
        const {},
      ).then((v) => (v['data'] as Map?)?.cast<String, dynamic>() ?? v);
}

class ApiException implements Exception {
  const ApiException(this.message, this.status);
  final String message;
  final int status;

  @override
  String toString() => message;
}

/// Dev-only demo credentials for the seeded mock user. Override at build time.
const devDemoEmail = String.fromEnvironment(
  'PRAYVOTION_DEMO_EMAIL',
  defaultValue: 'dev@example.com',
);
const devDemoPassword = String.fromEnvironment(
  'PRAYVOTION_DEMO_PASSWORD',
  defaultValue: 'password123',
);

@visibleForTesting
String defaultDevBaseUrl() => 'http://127.0.0.1:8000/api/v1';
