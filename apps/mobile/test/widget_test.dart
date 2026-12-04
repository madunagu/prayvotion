import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/app/app.dart';
import 'package:prayvotion/core/api/api_client.dart';
import 'package:prayvotion/core/api/api_providers.dart';

class _FakeApiClient extends ApiClient {
  @override
  String get baseUrl => 'fake://server';

  @override
  Future<bool> get isAuthenticated async => true;

  @override
  Future<List<dynamic>> home({int page = 1, int limit = 20}) async => const [];

  @override
  Future<Map<String, dynamic>> me() async => {
        'id': 'u1',
        'name': 'Dev',
        'email': 'dev@example.com',
      };

  @override
  Future<List<dynamic>> catalogue(String type, {String? q}) async => const [];
}

void main() {
  testWidgets(
    'app shows five primary iOS-style destinations',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(_FakeApiClient())],
          child: const PrayvotionApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CupertinoTabBar), findsOneWidget);
      for (final label in [
        'Home',
        'Search',
        'Library',
        'Ministers',
        'Profile',
      ]) {
        expect(find.text(label), findsWidgets);
      }
    },
  );
}
