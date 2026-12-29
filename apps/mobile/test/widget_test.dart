import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/app/app.dart';
import 'package:prayvotion/core/api/api_client.dart';
import 'package:prayvotion/core/api/api_providers.dart';
import 'package:prayvotion/core/navigation/tab_prefetch.dart';

class _FakeApiClient extends ApiClient {
  bool _signed = true;

  @override
  String get baseUrl => 'fake://server';

  @override
  bool get hasToken => _signed;

  @override
  Future<void> loadToken() async {}

  @override
  Future<void> saveToken(String? token) async {
    _signed = token != null && token.isNotEmpty;
  }

  @override
  Future<Map<String, dynamic>> login(String email, String password) async {
    await saveToken('fake-token');
    return {
      'data': {
        'token': 'fake-token',
        'user': {'id': 'u1', 'name': 'Dev', 'email': email},
      },
    };
  }

  @override
  Future<List<dynamic>> timeline({
    int page = 1,
    int limit = 30,
    String? category,
  }) async => const [];

  @override
  Future<List<dynamic>> allCategories() async => const [];

  @override
  Future<List<dynamic>> catalogue(String type, {String? q}) async => const [];

  @override
  Future<bool> get isAuthenticated async => _signed;

  @override
  Future<Map<String, dynamic>> me() async {
    if (!_signed) throw const ApiException('Unauthenticated.', 401);
    return {'id': 'u1', 'name': 'Dev', 'email': 'dev@example.com'};
  }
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

  testWidgets('guest can sign in from Profile and lands back on Profile', (
    tester,
  ) async {
    final api = _FakeApiClient().._signed = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const PrayvotionApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Not signed in'), findsWidgets);

    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoTextField), findsNWidgets(2));

    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      'dev@example.com',
    );
    await tester.enterText(
      find.byType(CupertinoTextField).at(1),
      'password123',
    );
    await tester.ensureVisible(find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();

    expect(api._signed, isTrue);
  });

  testWidgets('auth screen validates short passwords', (tester) async {
    final api = _FakeApiClient().._signed = false;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const PrayvotionApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(CupertinoTextField).at(0),
      'dev@example.com',
    );
    await tester.enterText(find.byType(CupertinoTextField).at(1), 'short');
    await tester.ensureVisible(find.text('Sign in').last);
    await tester.tap(find.text('Sign in').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );
  });
}
