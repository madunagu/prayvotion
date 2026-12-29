import '../../../core/api/api_client.dart';
import '../domain/search_result.dart';

/// Raised when search cannot reach the server (controller shows offline UI).
class SearchOfflineException implements Exception {}

abstract interface class SearchRepository {
  Future<List<SearchResult>> search(
    String query, {
    required String scope,
    String? language,
  });
}

/// Production repository backed by `GET /api/v1/search`.
class ApiSearchRepository implements SearchRepository {
  ApiSearchRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<SearchResult>> search(
    String query, {
    required String scope,
    String? language,
  }) async {
    try {
      final raw = await _api.search(query, scope: scope);
      return raw
          .whereType<Map>()
          .map((e) => SearchResult.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on ApiException catch (error) {
      if (error.status == 0 || error.message.contains('Cannot reach')) {
        throw SearchOfflineException();
      }
      rethrow;
    }
  }
}

class FakeSearchRepository implements SearchRepository {
  FakeSearchRepository(this._results);

  final Map<String, List<SearchResult>> _results;
  int calls = 0;

  @override
  Future<List<SearchResult>> search(
    String query, {
    required String scope,
    String? language,
  }) async {
    calls++;
    return _results[query.toLowerCase()] ?? [];
  }
}
