import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/api/api_client.dart';
import 'package:prayvotion/features/search/data/search_repository.dart';

class _StubApiClient extends ApiClient {
  _StubApiClient(this._handler);

  final Future<List<dynamic>> Function(String query, String scope) _handler;
  String? lastScope;

  @override
  Future<List<dynamic>> search(String query, {String scope = 'all'}) {
    lastScope = scope;
    return _handler(query, scope);
  }
}

void main() {
  test('maps API hits to SearchResult with media id + timestamp', () async {
    final api = _StubApiClient(
      (_, _) async => [
        {
          'type': 'transcript_segment',
          'id': 'media-9',
          'title': 'Hosanna',
          'excerpt': 'hosanna in the highest',
          'match_type': 'alias',
          'start_ms': 45000,
          'segment_id': 'seg-1',
        },
      ],
    );
    final repo = ApiSearchRepository(api);

    final results = await repo.search('hosana', scope: 'lyrics');

    expect(api.lastScope, 'lyrics');
    expect(results.single.id, 'media-9');
    expect(results.single.isTranscript, isTrue);
    expect(results.single.start, const Duration(seconds: 45));
  });

  test('connection failure maps to SearchOfflineException', () async {
    final api = _StubApiClient(
      (_, _) async => throw const ApiException('Cannot reach the server.', 0),
    );
    final repo = ApiSearchRepository(api);

    await expectLater(
      repo.search('hosanna', scope: 'all'),
      throwsA(isA<SearchOfflineException>()),
    );
  });
}
