import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fake_media_player.dart';
import 'playback_controller.dart';
import 'playback_state.dart';
import 'unified_media_player.dart';

/// App-level owner of the single playback session. Screens never create players.
///
/// TODO(phase-7): replace [FakeMediaPlayer] with the engine selected by ADR-0003
/// (just_audio adapter / Media3 + AVPlayer native bridge). The public API — and
/// therefore all UI and domain code — stays unchanged.
final unifiedMediaPlayerProvider = Provider<UnifiedMediaPlayer>((ref) {
  final player = FakeMediaPlayer();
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
