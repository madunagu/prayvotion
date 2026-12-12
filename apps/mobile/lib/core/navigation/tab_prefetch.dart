import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_providers.dart';

/// Indexes match the five StatefulShellBranch routes in app/router.dart.
abstract final class TabIndex {
  static const home = 0;
  static const search = 1;
  static const library = 2;
  static const ministers = 3;
  static const profile = 4;
}

/// Prefetched first-page data for every destination. Keeps tab switching instant
/// and lets the shell hide destinations that have no content (plan §5.2.4).
class TabPrefetchData {
  const TabPrefetchData({
    required this.loaded,
    required this.home,
    required this.categories,
    required this.playlists,
    required this.likes,
    required this.history,
    required this.ministers,
    required this.me,
  });

  final bool loaded;
  final List<dynamic> home;
  final List<dynamic> categories;
  final List<dynamic> playlists;
  final List<dynamic> likes;
  final List<dynamic> history;
  final List<dynamic> ministers;
  final Map<String, dynamic>? me;

  static const empty = TabPrefetchData(
    loaded: false,
    home: [],
    categories: [],
    playlists: [],
    likes: [],
    history: [],
    ministers: [],
    me: null,
  );

  /// Profile is always available (account identity); other tabs require content.
  bool hasContent(int index) {
    switch (index) {
      case TabIndex.home:
        return home.isNotEmpty;
      case TabIndex.search:
        return categories.isNotEmpty;
      case TabIndex.library:
        return playlists.isNotEmpty || likes.isNotEmpty || history.isNotEmpty;
      case TabIndex.ministers:
        return ministers.isNotEmpty;
      case TabIndex.profile:
        return true;
      default:
        return false;
    }
  }
}

class TabPrefetchController {
  TabPrefetchController(this._api);

  final ApiClient _api;
  final ValueNotifier<TabPrefetchData> notifier = ValueNotifier(
    TabPrefetchData.empty,
  );
  Future<void>? _inFlight;

  TabPrefetchData get data => notifier.value;

  /// Cache-first, single-flight prefetch. Concurrent callers share one future so
  /// switching tabs never starts a second wave of requests (or a new spin state).
  Future<void> prefetch({bool force = false}) {
    final inFlight = _inFlight;
    if (inFlight != null) return inFlight;
    if (!force && notifier.value.loaded) return Future.value();

    final future = _runPrefetch();
    _inFlight = future;
    return future.whenComplete(() => _inFlight = null);
  }

  Future<void> _runPrefetch() async {
    Future<T> safe<T>(Future<T> Function() request, T fallback) async {
      try {
        return await request();
      } catch (_) {
        return fallback;
      }
    }

    if (!await safe(() async => await _api.isAuthenticated, false)) {
      // A failed login must not discard public endpoints (timeline/categories).
      await safe(() async {
        await _api.login(devDemoEmail, devDemoPassword);
        return true;
      }, false);
    }
    final results = await Future.wait<dynamic>([
      safe(() => _api.timeline(page: 1, limit: 30), const <dynamic>[]),
      safe(() => _api.allCategories(), const <dynamic>[]),
      safe(() => _api.playlists(), const <dynamic>[]),
      safe(() => _api.likes(), const <dynamic>[]),
      safe(() => _api.history(), const <dynamic>[]),
      safe(() => _api.catalogue('artists'), const <dynamic>[]),
      safe<Map<String, dynamic>?>(() => _api.me(), null),
    ]);

    notifier.value = TabPrefetchData(
      loaded: true,
      home: results[0] as List<dynamic>,
      categories: results[1] as List<dynamic>,
      playlists: results[2] as List<dynamic>,
      likes: results[3] as List<dynamic>,
      history: results[4] as List<dynamic>,
      ministers: results[5] as List<dynamic>,
      me: results[6] as Map<String, dynamic>?,
    );
  }

  void dispose() => notifier.dispose();
}

final tabPrefetchProvider = Provider<TabPrefetchController>((ref) {
  final controller = TabPrefetchController(ref.read(apiClientProvider));
  ref.onDispose(controller.dispose);
  return controller;
});
