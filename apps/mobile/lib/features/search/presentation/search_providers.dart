import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_providers.dart';
import '../data/search_repository.dart';
import 'search_controller.dart';

/// App-scoped search controller wired to the real API repository. The
/// controller debounces input, cancels obsolete requests and keeps recent
/// searches for the session (persist recents in Drift when that lands).
final searchControllerProvider = Provider<SearchController>((ref) {
  final controller = SearchController(
    ApiSearchRepository(ref.watch(apiClientProvider)),
  );
  ref.onDispose(controller.dispose);
  return controller;
});
