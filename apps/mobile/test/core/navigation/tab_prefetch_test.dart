import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/navigation/tab_prefetch.dart';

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
