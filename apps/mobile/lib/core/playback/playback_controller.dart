import 'dart:async';
import 'dart:math';

import 'playback_descriptor.dart';
import 'playback_state.dart';
import 'quality_resolver.dart';
import 'playback_repeat_mode.dart';
import 'unified_media_player.dart';

/// Owns the queue and user-facing state; the [UnifiedMediaPlayer] owns native
/// playback. Invariants (plan §5.4): exactly one session, and mode/quality changes
/// preserve media id, position, play state, queue and speed.
class PlaybackController {
  PlaybackController(this._player, {QualityResolver? resolver})
    : _resolver = resolver ?? const QualityResolver() {
    _subscription = _player.playbackStream.listen((snapshot) {
      _snapshot = snapshot;
      _publish();
    });
  }

  final UnifiedMediaPlayer _player;
  final QualityResolver _resolver;
  late final StreamSubscription<PlaybackSnapshot> _subscription;
  final StreamController<PlaybackState> _stateController =
      StreamController<PlaybackState>.broadcast();
  final Random _random = Random();
  final List<int> _playedIndexes = <int>[];

  final List<MediaPlaybackItem> _queue = <MediaPlaybackItem>[];
  int _index = -1;
  PlaybackMode _mode = PlaybackMode.audio;
  QualityPreset _quality = QualityPreset.auto;
  double _speed = 1.0;
  PlaybackRepeatMode _repeatMode = PlaybackRepeatMode.off;
  bool _shuffle = false;
  bool _dataSaver = false;
  PlaybackDescriptor? _descriptor;
  PlaybackSnapshot _snapshot = PlaybackSnapshot.initial;

  PlaybackState _state = PlaybackState.initial;
  PlaybackState get state => _state;
  Stream<PlaybackState> get stateStream => _stateController.stream;

  void _publish() {
    _state = PlaybackState(
      snapshot: _snapshot,
      queue: List.unmodifiable(_queue),
      currentIndex: _index,
      mode: _mode,
      quality: _quality,
      speed: _speed,
      repeatMode: _repeatMode,
      shuffle: _shuffle,
      dataSaver: _dataSaver,
      descriptor: _descriptor,
    );
    if (!_stateController.isClosed) _stateController.add(_state);
  }

  Future<void> loadQueue(
    List<MediaPlaybackItem> items, {
    int startIndex = 0,
  }) async {
    if (items.isEmpty) return;
    _queue
      ..clear()
      ..addAll(items);
    _index = startIndex.clamp(0, items.length - 1);
    _playedIndexes
      ..clear()
      ..add(_index);
    final item = _queue[_index];
    _mode = item.availableModes.contains(_mode) ? _mode : PlaybackMode.audio;
    await _player.load(item);
    await _player.setMode(_mode);
    await _player.setQuality(_quality);
    await _player.setSpeed(_speed);
    _publish();
  }

  /// Bind a freshly fetched playback descriptor. Data Saver forces audio-only;
  /// an initial position enables timestamp deep links from search results.
  Future<void> applyDescriptor(
    PlaybackDescriptor descriptor, {
    Duration? initialPosition,
  }) async {
    _descriptor = descriptor;
    if (_dataSaver && descriptor.availableModes.contains(PlaybackMode.audio)) {
      _mode = PlaybackMode.audio;
      await _player.setMode(_mode);
    }
    if (initialPosition != null) {
      await _player.seek(initialPosition);
    }
    _publish();
  }

  Future<void> play() => _player.play();
  Future<void> pause() => _player.pause();

  Future<void> togglePlay() => _snapshot.isPlaying ? pause() : play();

  Future<void> seek(Duration position) => _player.seek(position);

  /// Alias kept for callers that speak in queue terms.
  Future<void> jumpTo(int index) => playIndex(index);

  /// Jump to an existing queue entry without recreating the session (plan §5.9).
  Future<void> playIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _index = index;
    _playedIndexes.add(index);
    await _player.load(_queue[index]);
    await _player.setMode(_mode);
    await _player.setQuality(_quality);
    await _player.setSpeed(_speed);
    _publish();
  }

  Future<void> addToQueue(MediaPlaybackItem item) async {
    _queue.add(item);
    _publish();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex < 0 || newIndex > _queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex == oldIndex) return;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (_index == oldIndex) {
      _index = newIndex;
    } else if (oldIndex < _index && newIndex >= _index) {
      _index -= 1;
    } else if (oldIndex > _index && newIndex <= _index) {
      _index += 1;
    }
    _publish();
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;

    if (_shuffle) {
      if (_queue.length == 1) {
        await seek(Duration.zero);
        return;
      }
      final unplayed = List<int>.generate(
        _queue.length,
        (i) => i,
      ).where((i) => !_playedIndexes.contains(i)).toList();
      if (unplayed.isEmpty) {
        _playedIndexes.clear();
        _playedIndexes.add(_index);
      }
      final candidates = unplayed.isEmpty
          ? List<int>.generate(
              _queue.length,
              (i) => i,
            ).where((i) => i != _index).toList()
          : unplayed;
      _index = candidates[_random.nextInt(candidates.length)];
    } else if (_index + 1 < _queue.length) {
      _index += 1;
    } else if (_repeatMode == PlaybackRepeatMode.all) {
      _index = 0;
    } else {
      return;
    }

    _playedIndexes.add(_index);
    await _player.load(_queue[_index]);
    _publish();
  }

  Future<void> previous() async {
    if (_index <= 0) return;
    if (_snapshot.position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    _index -= 1;
    await _player.load(_queue[_index]);
    _publish();
  }

  /// Called when the engine reaches the end of a track.
  Future<void> handleTrackEnd() async {
    if (_repeatMode == PlaybackRepeatMode.one) {
      await seek(Duration.zero);
      await play();
      return;
    }
    await next();
  }

  /// A requested video mode is ignored when the current item has no video (e.g.
  /// an offline audio-only download), so playback continues uninterrupted.
  Future<void> setMode(PlaybackMode requested) async {
    final item = state.current;
    if (item == null) return;
    if (_dataSaver) return; // Data Saver locks playback to audio.
    final target = item.availableModes.contains(requested)
        ? requested
        : PlaybackMode.audio;

    final before = _player.snapshot;
    await _player.setMode(target);
    await _restoreInvariants(before);
    _mode = target;
    _publish();
  }

  /// Maps presets to renditions that actually exist; unavailable profiles are
  /// silently ignored rather than advertised (plan §11.0.2).
  Future<void> setQuality(QualityPreset quality) async {
    final descriptor = _descriptor;
    if (descriptor != null) {
      final resolved = _resolver.resolve(
        descriptor: descriptor,
        mode: _mode,
        preset: quality,
        dataSaver: _dataSaver,
      );
      if (resolved == null) return;
    }

    final before = _player.snapshot;
    await _player.setQuality(quality);
    await _restoreInvariants(before);
    _quality = quality;
    _publish();
  }

  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed);
    _speed = speed;
    _publish();
  }

  void setPlaybackRepeatMode(PlaybackRepeatMode mode) {
    _repeatMode = mode;
    _publish();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    _playedIndexes
      ..clear()
      ..add(_index);
    _publish();
  }

  Future<void> setDataSaver(bool enabled) async {
    _dataSaver = enabled;
    if (enabled) {
      _quality = QualityPreset.minimal;
      if (_descriptor?.availableModes.contains(PlaybackMode.audio) ?? false) {
        _mode = PlaybackMode.audio;
        await _player.setMode(_mode);
      }
    }
    _publish();
  }

  /// Defensive restoration: if a native engine resets its source on a rendition
  /// change, we put the timeline and play state back. Does not recreate the session.
  Future<void> _restoreInvariants(PlaybackSnapshot before) async {
    final after = _player.snapshot;
    if (after.mediaId != before.mediaId) {
      final item = state.current;
      if (item != null) {
        await _player.load(item, initialPosition: before.position);
      }
    }
    if (_player.snapshot.position != before.position) {
      await _player.seek(before.position);
    }
    if (_player.snapshot.isPlaying != before.isPlaying) {
      if (before.isPlaying) {
        await _player.play();
      } else {
        await _player.pause();
      }
    }
  }

  void dispose() {
    _subscription.cancel();
    _stateController.close();
    // The global player is disposed by the app-level owner, not by a screen.
  }
}
