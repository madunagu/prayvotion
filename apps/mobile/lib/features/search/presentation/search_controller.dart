import 'dart:async';

import 'package:prayvotion/features/search/data/search_repository.dart';
import 'package:prayvotion/features/search/domain/search_result.dart';

enum SearchStatus { initial, loading, success, error, offline }

class SearchState {
  final String query;
  final String scope;
  final SearchStatus status;
  final List<SearchResult> results;
  final List<String> recentSearches;
  final String? error;

  const SearchState({
    this.query = '',
    this.scope = 'all',
    this.status = SearchStatus.initial,
    this.results = const [],
    this.recentSearches = const [],
    this.error,
  });

  SearchState copyWith({
    String? query,
    String? scope,
    SearchStatus? status,
    List<SearchResult>? results,
    List<String>? recentSearches,
    String? error,
    bool clearError = false,
  }) => SearchState(
    query: query ?? this.query,
    scope: scope ?? this.scope,
    status: status ?? this.status,
    results: results ?? this.results,
    recentSearches: recentSearches ?? this.recentSearches,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Debounces input, cancels obsolete requests, keeps recent searches locally and
/// exposes loading/empty/error/offline states (plan §5.6).
class SearchController {
  SearchController(
    this._repository, {
    this.debounce = const Duration(milliseconds: 300),
  });

  final SearchRepository _repository;
  final Duration debounce;
  Timer? _timer;
  AsyncValue? _inFlight;

  SearchState _state = const SearchState();
  SearchState get state => _state;
  final _stateController = StreamController<SearchState>.broadcast();
  Stream<SearchState> get stateStream => _stateController.stream;

  void _emit(SearchState next) {
    _state = next;
    if (!_stateController.isClosed) _stateController.add(next);
  }

  void onQueryChanged(String query) {
    _timer?.cancel();
    _emit(_state.copyWith(query: query, clearError: true));
    if (query.trim().length < 2) {
      _emit(_state.copyWith(status: SearchStatus.initial, results: const []));
      return;
    }
    _timer = Timer(debounce, () => submit(query));
  }

  void setScope(String scope) {
    _emit(_state.copyWith(scope: scope));
    if (_state.query.trim().length >= 2) submit(_state.query);
  }

  Future<void> submit(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;

    final token = Object();
    _inFlight = AsyncValue(token);
    _emit(
      _state.copyWith(
        status: SearchStatus.loading,
        results: const [],
        clearError: true,
      ),
    );

    try {
      final results = await _repository.search(trimmed, scope: _state.scope);
      if (_inFlight?.value != token) return; // obsolete request discarded

      final recents = [
        trimmed,
        ..._state.recentSearches.where((s) => s != trimmed),
      ].take(8).toList();
      _emit(
        _state.copyWith(
          query: trimmed,
          status: SearchStatus.success,
          results: results,
          recentSearches: recents,
          clearError: true,
        ),
      );
    } on SearchOfflineException {
      if (_inFlight?.value == token) {
        _emit(
          _state.copyWith(
            status: SearchStatus.offline,
            error: 'You are offline.',
          ),
        );
      }
    } catch (error) {
      if (_inFlight?.value == token) {
        _emit(_state.copyWith(status: SearchStatus.error, error: '$error'));
      }
    }
  }

  void dispose() {
    _timer?.cancel();
    _stateController.close();
  }
}

class SearchOfflineException implements Exception {}

class AsyncValue {
  const AsyncValue(this.value);
  final Object value;
}
