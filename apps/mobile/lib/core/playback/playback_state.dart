import 'playback_descriptor.dart';
import 'playback_repeat_mode.dart';
import 'unified_media_player.dart';

/// Immutable, UI-facing state. There is exactly one of these per app.
class PlaybackState {
  final PlaybackSnapshot snapshot;
  final List<MediaPlaybackItem> queue;
  final int currentIndex;
  final PlaybackMode mode;
  final QualityPreset quality;
  final double speed;
  final PlaybackRepeatMode repeatMode;
  final bool shuffle;
  final bool dataSaver;
  final PlaybackDescriptor? descriptor;

  const PlaybackState({
    required this.snapshot,
    this.queue = const [],
    this.currentIndex = -1,
    required this.mode,
    required this.quality,
    this.speed = 1.0,
    this.repeatMode = PlaybackRepeatMode.off,
    this.shuffle = false,
    this.dataSaver = false,
    this.descriptor,
  });

  MediaPlaybackItem? get current =>
      currentIndex >= 0 && currentIndex < queue.length
      ? queue[currentIndex]
      : null;

  static const initial = PlaybackState(
    snapshot: PlaybackSnapshot.initial,
    mode: PlaybackMode.audio,
    quality: QualityPreset.auto,
  );
}
