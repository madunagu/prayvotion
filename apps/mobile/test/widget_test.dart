import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/app/app.dart';
import 'package:prayvotion/core/api/api_client.dart';
import 'package:prayvotion/core/api/api_providers.dart';
import 'package:prayvotion/core/navigation/tab_prefetch.dart';

class _FakeApiClient extends ApiClient {
  @override
  String get baseUrl => 'fake://server';

  @override
  Future<bool> get isAuthenticated async => true;

  @override
  Future<Map<String, dynamic>> me() async => {
    'id': 'u1',
    'name': 'Dev',
    'email': 'dev@example.com',
  };
}

void main() {
  testWidgets('app shows five destinations when all have prefetched content', (
    tester,
  ) async {
    final prefetch = TabPrefetchController(_FakeApiClient());
    prefetch.notifier.value = TabPrefetchData(
      loaded: true,
      home: const [
        {
          'title': 'Item',
          'reasons': ['test'],
        },
      ],
      categories: const [
        {'name': 'Worship', 'slug': 'worship'},
      ],
      playlists: const [
        {'id': 'p1', 'title': 'Playlist'},
      ],
      likes: const [
        {'id': 'm1', 'title': 'Liked'},
      ],
      history: const [
        {'id': 'h1', 'media_id': 'm1'},
      ],
      ministers: const [
        {'id': 'a1', 'name': 'Minister'},
      ],
      me: const {'id': 'u1'},
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(_FakeApiClient()),
          tabPrefetchProvider.overrideWithValue(prefetch),
        ],
        child: const PrayvotionApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoTabBar), findsOneWidget);
    for (final label in ['Home', 'Search', 'Library', 'Ministers', 'Profile']) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('empty destinations auto-hide but profile and search remain', (
    tester,
  ) async {
    final prefetch = TabPrefetchController(_FakeApiClient());
    prefetch.notifier.value = TabPrefetchData(
      loaded: true,
      home: const [],
      categories: const [],
      playlists: const [],
      likes: const [],
      history: const [],
      ministers: const [],
      me: const {'id': 'u1'},
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(_FakeApiClient()),
          tabPrefetchProvider.overrideWithValue(prefetch),
        ],
        child: const PrayvotionApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CupertinoTabBar), findsOneWidget);
    expect(find.text('Profile'), findsWidgets);
    expect(find.text('Search'), findsWidgets);
    expect(find.text('Ministers'), findsNothing);
  });
}
