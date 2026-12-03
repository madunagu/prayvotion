import 'package:prayvotion/features/search/domain/search_result.dart';

abstract interface class SearchRepository {
  Future<List<SearchResult>> search(
    String query, {
    required String scope,
    String? language,
  });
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
