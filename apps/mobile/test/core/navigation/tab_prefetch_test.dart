import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/api/api_client.dart';
import 'package:prayvotion/core/navigation/tab_prefetch.dart';

class _PartiallyFailingClient extends ApiClient {
  @override
  Future<bool> get isAuthenticated async => true;

  @override
  Future<List<dynamic>> timeline({
    int page = 1,
    int limit = 30,
    String? category,
  }) async => const [];

  @override
  Future<List<dynamic>> allCategories() async => const [
    {'name': 'Worship', 'slug': 'worship'},
  ];

  @override
  Future<List<dynamic>> playlists() async => throw StateError('boom');

  @override
  Future<List<dynamic>> likes() async => const [
    {'id': 'm1'},
  ];

  @override
  Future<List<dynamic>> history() async => const [];

  @override
  Future<List<dynamic>> catalogue(String type, {String? q}) async => const [
    {'id': 'a1', 'name': 'Minister'},
  ];

  @override
  Future<Map<String, dynamic>> me() async => {'id': 'u1'};
}

TabPrefetchData _data({
  List<dynamic> home = const [],
  List<dynamic> categories = const [],
  List<dynamic> playlists = const [],
  List<dynamic> likes = const [],
  List<dynamic> history = const [],
  List<dynamic> ministers = const [],
  bool loaded = true,
}) => TabPrefetchData(
  loaded: loaded,
  home: home,
  categories: categories,
  playlists: playlists,
  likes: likes,
  history: history,
  ministers: ministers,
  me: {'id': 'u1'},
);

void main() {
  test('empty tabs are hidden once prefetch completes, profile stays', () {
    final data = _data();
    expect(data.hasContent(TabIndex.home), isFalse);
    expect(data.hasContent(TabIndex.search), isFalse);
    expect(data.hasContent(TabIndex.library), isFalse);
    expect(data.hasContent(TabIndex.ministers), isFalse);
    expect(
      data.hasContent(TabIndex.profile),
      isTrue,
      reason: 'account/settings always reachable',
    );
  });

  test('one failing endpoint does not blank every other tab', () async {
    final controller = TabPrefetchController(_PartiallyFailingClient());
    await controller.prefetch();

    expect(controller.data.loaded, isTrue);
    expect(controller.data.categories, isNotEmpty);
    expect(controller.data.likes, isNotEmpty);
    expect(controller.data.ministers, isNotEmpty);
    expect(controller.data.me?['id'], 'u1');
    controller.dispose();
  });

  test('tabs with prefetched content remain visible', () {
    final data = _data(
      home: ['item'],
      categories: ['worship'],
      likes: ['media'],
      ministers: ['artist'],
    );
    expect(data.hasContent(TabIndex.home), isTrue);
    expect(data.hasContent(TabIndex.search), isTrue);
    expect(data.hasContent(TabIndex.library), isTrue);
    expect(data.hasContent(TabIndex.ministers), isTrue);
  });
}
