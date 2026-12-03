import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';

/// Separate immersive route, not a sixth bottom-navigation destination.
/// Lyrics occupy the main area; artwork is atmosphere, not the focus (plan §5.2.3).
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);
    final item = state?.current;

    return Scaffold(
      appBar: AppBar(title: const Text('Now Playing'), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              item?.title ?? 'Nothing playing',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              item?.artistNames.join(', ') ?? '',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Expanded(
              child: Center(
                child: Text(
                  'Lyrics / transcript view\n(synchronised, manual-scroll and unavailable states — Phase 7)',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ),
            Slider(
              min: 0,
              max:
                  state?.snapshot.duration.inMilliseconds.toDouble().clamp(
                    1,
                    double.infinity,
                  ) ??
                  1,
              value: state?.snapshot.position.inMilliseconds.toDouble() ?? 0,
              onChanged: (value) =>
                  controller.seek(Duration(milliseconds: value.toInt())),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: 'Mode',
                  icon: Icon(
                    state?.mode == PlaybackMode.video
                        ? Icons.movie
                        : Icons.audiotrack,
                  ),
                  onPressed: () => controller.setMode(
                    state?.mode == PlaybackMode.video
                        ? PlaybackMode.audio
                        : PlaybackMode.video,
                  ),
                ),
                IconButton(
                  tooltip: state?.snapshot.isPlaying == true ? 'Pause' : 'Play',
                  icon: Icon(
                    state?.snapshot.isPlaying == true
                        ? Icons.pause
                        : Icons.play_arrow,
                  ),
                  iconSize: 36,
                  onPressed: controller.togglePlay,
                ),
                IconButton(
                  tooltip: 'Quality',
                  icon: const Icon(Icons.settings_rounded),
                  onPressed: () => controller.setQuality(
                    state?.quality == QualityPreset.auto
                        ? QualityPreset.low
                        : QualityPreset.auto,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
