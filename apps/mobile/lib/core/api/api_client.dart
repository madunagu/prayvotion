import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  String get baseUrl => _dio.options.baseUrl;

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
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
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, token);
    }
  }

  Future<bool> get isAuthenticated async => (_token ?? '').isNotEmpty;

  Future<T> _get<T>(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await _dio.get<T>(path, queryParameters: query);
      return response.data as T;
    } on DioException catch (error) {
      throw ApiException(
        error.response?.data?['message'] as String? ?? _networkMessage(error),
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
        error.response?.data?['message'] as String? ?? _networkMessage(error),
        error.response?.statusCode ?? 0,
      );
    }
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

  Future<Map<String, dynamic>> login(String email, String password) =>
      _post<Map<String, dynamic>>('/auth/login', {
        'email': email,
        'password': password,
      }).then((data) async {
        final token = (data['data'] as Map?)?['token'] as String?;
        await saveToken(token);
        return data;
      });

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

  Future<Map<String, dynamic>?> playback(String id) async {
    try {
      final data = await _get<Map<String, dynamic>>('/media/$id/playback');
      return (data['data'] as Map?)?.cast<String, dynamic>();
    } on ApiException {
      return null; // unavailable/processing
    }
  }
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
