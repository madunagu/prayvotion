import 'dart:async';

/// Presentation of a single logical media item. One item may have both audio and
/// video representations that share one timeline (plan §5.4, §11).
enum PlaybackMode { audio, video }

/// Quality presets map to *available* server renditions, never hard-coded URLs.
enum QualityPreset { auto, high, standard, low, minimal }

class MediaPlaybackItem {
  final String mediaId;
  final String title;
  final List<String> artistNames;
  final String artworkUrl;
  final bool hasAudio;
  final bool hasVideo;

  /// Playable source for the active representation. `asset:<name>` for a bundled
  /// asset, or an https URL / short-lived signed HLS manifest in production. The
  /// native engine owns rendering; UI never constructs this.
  final String? sourceUrl;

  const MediaPlaybackItem({
    required this.mediaId,
    required this.title,
    required this.artistNames,
    required this.artworkUrl,
    required this.hasAudio,
    required this.hasVideo,
    this.sourceUrl,
  });

  Set<PlaybackMode> get availableModes => {
    if (hasAudio) PlaybackMode.audio,
    if (hasVideo) PlaybackMode.video,
  };
}

/// A single immutable view of the native playback session.
class PlaybackSnapshot {
  final String? mediaId;
  final Duration position;
  final Duration duration;
  final Duration bufferedPosition;
  final bool isPlaying;
  final bool isBuffering;
  final PlaybackMode mode;
  final QualityPreset quality;
  final Object? error;

  const PlaybackSnapshot({
    this.mediaId,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.isPlaying = false,
    this.isBuffering = false,
    required this.mode,
    required this.quality,
    this.error,
  });

  static const initial = PlaybackSnapshot(
    mode: PlaybackMode.audio,
    quality: QualityPreset.auto,
  );

  PlaybackSnapshot copyWith({
    String? mediaId,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    bool? isPlaying,
    bool? isBuffering,
    PlaybackMode? mode,
    QualityPreset? quality,
    Object? error,
    bool clearError = false,
  }) {
    return PlaybackSnapshot(
      mediaId: mediaId ?? this.mediaId,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      mode: mode ?? this.mode,
      quality: quality ?? this.quality,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Platform-specific engines (just_audio, Media3, AVPlayer, offline local source)
/// live behind this interface. UI and domain code never touch them directly.
abstract interface class UnifiedMediaPlayer {
  Future<void> load(
    MediaPlaybackItem item, {
    Duration initialPosition = Duration.zero,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setMode(PlaybackMode mode);
  Future<void> setQuality(QualityPreset quality);
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> dispose();

  PlaybackSnapshot get snapshot;
  Stream<PlaybackSnapshot> get playbackStream;
}
