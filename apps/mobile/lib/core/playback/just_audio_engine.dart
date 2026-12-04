import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'unified_media_player.dart';

/// Production audio adapter behind [UnifiedMediaPlayer] using `just_audio`
/// (plan §3.1, ADR-0003). Audio-first; a native Media3/AVPlayer bridge for
/// shared audio/video sessions remains a Phase 1 target. Platform-specific code
/// stays isolated here; UI/domain never import just_audio.
class JustAudioEngine implements UnifiedMediaPlayer {
  JustAudioEngine() {
    _configureSession();
    _player.positionStream.listen((_) => _emit());
    _player.playingStream.listen((_) => _emit());
    _player.durationStream.listen((_) => _emit());
    _player.processingStateStream.listen((_) => _emit());
  }

  Future<void> _configureSession() async {
    // Required on Android for audio focus, speaker routing and interruption handling.
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      await session.setActive(true);
    } catch (_) {
      // Audio may still work without a configured session; surface via snapshot.
    }
  }

  final AudioPlayer _player = AudioPlayer();
  final StreamController<PlaybackSnapshot> _controller =
      StreamController<PlaybackSnapshot>.broadcast();

  PlaybackMode _mode = PlaybackMode.audio;
  QualityPreset _quality = QualityPreset.auto;
  PlaybackSnapshot _snapshot = PlaybackSnapshot.initial;

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get playbackStream => _controller.stream;

  void _emit() {
    final position = _player.position;
    _snapshot = _snapshot.copyWith(
      position: position,
      duration: _player.duration ?? _snapshot.duration,
      bufferedPosition: _player.bufferedPosition,
      isPlaying: _player.playing,
      isBuffering:
          _player.processingState == ProcessingState.buffering ||
          _player.processingState == ProcessingState.loading,
      mode: _mode,
      quality: _quality,
    );
    if (!_controller.isClosed) _controller.add(_snapshot);
  }

  @override
  Future<void> load(
    MediaPlaybackItem item, {
    Duration initialPosition = Duration.zero,
  }) async {
    _snapshot = _snapshot.copyWith(mediaId: item.mediaId, clearError: true);
    final source = item.sourceUrl;
    try {
      if (source == null) {
        // No audio source supplied; keep timeline coherent without recreating a session.
      } else if (source.startsWith('asset:')) {
        // sourceUrl uses `asset:<name>`; the file is bundled under assets/<name>.
        await _player.setAsset('assets/${source.substring('asset:'.length)}');
      } else if (source.endsWith('.m3u8')) {
        await _player.setAudioSource(AudioSource.uri(Uri.parse(source))); // HLS
      } else {
        await _player.setUrl(source);
      }
      if (initialPosition > Duration.zero) await _player.seek(initialPosition);
    } catch (error) {
      _snapshot = _snapshot.copyWith(error: error);
      _emit();
      rethrow;
    }
    _emit();
  }

  @override
  Future<void> play() async {
    await _player.play();
    _emit();
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    _emit();
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _emit();
  }

  @override
  Future<void> setMode(PlaybackMode mode) async {
    // Preserve position/play-state; mode change doesn't recreate the session.
    _mode = mode;
    _emit();
  }

  @override
  Future<void> setQuality(QualityPreset quality) async {
    _quality = quality;
    _emit();
  }

  @override
  Future<void> setVolume(double volume) async =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setSpeed(speed);
    _emit();
  }

  @override
  Future<void> dispose() async {
    await _player.dispose();
    await _controller.close();
  }
}
