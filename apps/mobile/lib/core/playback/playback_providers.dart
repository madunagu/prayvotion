import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'just_audio_engine.dart';
import 'playback_controller.dart';
import 'playback_state.dart';
import 'unified_media_player.dart';

/// App-level owner of the single playback session. Screens never create players.
///
/// App-level playback engine. Production uses [JustAudioEngine] (just_audio) for
/// audio; a native Media3/AVPlayer bridge for shared audio/video is a Phase 1
/// target. The `UnifiedMediaPlayer` interface keeps the rest of the app unchanged.
final unifiedMediaPlayerProvider = Provider<UnifiedMediaPlayer>((ref) {
  final player = JustAudioEngine();
  ref.onDispose(player.dispose);
  return player;
});

final playbackControllerProvider = Provider<PlaybackController>((ref) {
  final controller = PlaybackController(ref.watch(unifiedMediaPlayerProvider));
  ref.onDispose(controller.dispose);
  return controller;
});

final playbackStateProvider = StreamProvider<PlaybackState>((ref) {
  return ref.watch(playbackControllerProvider).stateStream;
});
