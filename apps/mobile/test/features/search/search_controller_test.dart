import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/features/search/data/search_repository.dart';
import 'package:prayvotion/features/search/domain/search_result.dart';
import 'package:prayvotion/features/search/presentation/search_controller.dart';

class FailingRepository implements SearchRepository {
  @override
  Future<List<SearchResult>> search(
    String query, {
    required String scope,
    String? language,
  }) async {
    throw SearchOfflineException();
  }
}

void main() {
  const result = SearchResult(
    type: 'transcript_segment',
    id: 'media-1',
    title: 'The Shepherd Psalm',
    excerpt: 'The Lord is my shepherd',
    matchType: 'typo',
    start: Duration(milliseconds: 125000),
    end: Duration(milliseconds: 129500),
    segmentId: 'seg-1',
    transcriptVersion: 3,
  );

  test('debounced input issues one search and stores recent queries', () async {
    final repo = FakeSearchRepository({
      'shepherd': [result],
    });
    final controller = SearchController(
      repo,
      debounce: const Duration(milliseconds: 5),
    );

    controller.onQueryChanged('s');
    expect(controller.state.query, 's');
    controller.onQueryChanged('shepherd');
    await Future<void>.delayed(const Duration(milliseconds: 40));

    expect(repo.calls, 1, reason: 'Obsolete keystroke was cancelled');
    expect(controller.state.status, SearchStatus.success);
    expect(controller.state.results, [result]);
    expect(controller.state.recentSearches, ['shepherd']);
    controller.dispose();
  });

  test('short query is ignored', () async {
    final repo = FakeSearchRepository({});
    final controller = SearchController(
      repo,
      debounce: const Duration(milliseconds: 5),
    );
    controller.onQueryChanged('a');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repo.calls, 0);
    expect(controller.state.status, SearchStatus.initial);
    controller.dispose();
  });

  test('offline errors surface a dedicated state', () async {
    final controller = SearchController(FailingRepository());
    await controller.submit('shepherd');
    expect(controller.state.status, SearchStatus.offline);
    expect(controller.state.error, 'You are offline.');
    controller.dispose();
  });

  test('transcript result preserves timestamp for deep link', () async {
    final repo = FakeSearchRepository({
      'shepherd': [result],
    });
    final controller = SearchController(repo);
    await controller.submit('shepherd');
    final hit = controller.state.results.single;
    expect(hit.isTranscript, isTrue);
    expect(hit.start, const Duration(milliseconds: 125000));
    expect(hit.segmentId, 'seg-1');
    expect(hit.transcriptVersion, 3);
    controller.dispose();
  });

  test('scope change re-runs the current query', () async {
    final repo = FakeSearchRepository({
      'shepherd': [result],
    });
    final controller = SearchController(repo);
    await controller.submit('shepherd');
    controller.setScope('lyrics');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(repo.calls, 2);
    expect(controller.state.scope, 'lyrics');
    controller.dispose();
  });
}
