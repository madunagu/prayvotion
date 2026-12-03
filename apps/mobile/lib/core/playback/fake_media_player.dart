import 'dart:async';

import 'unified_media_player.dart';

/// In-memory engine used by unit tests. Models a single native session: changing
/// mode or quality keeps the same timeline by default.
class FakeMediaPlayer implements UnifiedMediaPlayer {
  FakeMediaPlayer({PlaybackSnapshot? initial})
    : _snapshot = initial ?? PlaybackSnapshot.initial;

  final StreamController<PlaybackSnapshot> _controller =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot;
  bool _disposed = false;

  /// Test hook: when true, setMode resets the timeline to simulate a naive
  /// platform implementation that rebuilds its source. The controller must
  /// restore position/play state regardless (plan §5.4 invariants).
  bool resetPositionOnModeChange = false;

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get playbackStream => _controller.stream;

  void _emit(PlaybackSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    _controller.add(next);
  }

  @override
  Future<void> load(
    MediaPlaybackItem item, {
    Duration initialPosition = Duration.zero,
  }) async {
    _emit(
      _snapshot.copyWith(
        mediaId: item.mediaId,
        position: initialPosition,
        duration: const Duration(minutes: 4),
        clearError: true,
      ),
    );
  }

  @override
  Future<void> play() async =>
      _emit(_snapshot.copyWith(isPlaying: true, clearError: true));

  @override
  Future<void> pause() async => _emit(_snapshot.copyWith(isPlaying: false));

  @override
  Future<void> seek(Duration position) async =>
      _emit(_snapshot.copyWith(position: position));

  @override
  Future<void> setMode(PlaybackMode mode) async {
    _emit(
      resetPositionOnModeChange
          ? _snapshot.copyWith(
              mode: mode,
              position: Duration.zero,
              isPlaying: false,
            )
          : _snapshot.copyWith(mode: mode),
    );
  }

  @override
  Future<void> setQuality(QualityPreset quality) async =>
      _emit(_snapshot.copyWith(quality: quality));

  @override
  Future<void> setVolume(double volume) async {
    // Volume is delegated to the native engine; no snapshot field needed here.
  }

  @override
  Future<void> setSpeed(double speed) async {
    // Speed is tracked by the controller; the native engine applies it.
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _controller.close();
  }
}
