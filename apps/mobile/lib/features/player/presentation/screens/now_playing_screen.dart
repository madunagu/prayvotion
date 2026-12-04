import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/playback/lyrics_sync.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';

/// Separate immersive route, not a sixth bottom-navigation destination.
/// Lyrics-first; a labelled transcript/lyric source is never presented as verified.
class NowPlayingScreen extends ConsumerWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);
    final item = state?.current;

    final lyrics = LyricsSync.from(const [
      LyricSegment(startMs: 0, endMs: 1500, text: '♪', source: 'transcript'),
      LyricSegment(
        startMs: 1500,
        endMs: 3000,
        text: 'Sample worship tone',
        source: 'lyric',
      ),
    ]);
    final activeIndex = lyrics.activeIndexAt(
      state?.snapshot.position.inMilliseconds ?? 0,
    );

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
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < lyrics.segments.length; i++)
                    _lyricRow(context, lyrics, i, activeIndex),
                ],
              ),
            ),
            _progressSlider(
              duration: state?.snapshot.duration ?? Duration.zero,
              position: state?.snapshot.position ?? Duration.zero,
              onSeek: (position) => controller.seek(position),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  tooltip: state?.mode == PlaybackMode.video ? 'Mode' : 'Mode',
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

  /// Clamps value into [min,max] so transient position>duration stream states
  /// cannot throw an out-of-range Slider assertion while audio loads/seeks.
  Widget _progressSlider({
    required Duration duration,
    required Duration position,
    required ValueChanged<Duration> onSeek,
  }) {
    final maxMs = duration.inMilliseconds.toDouble();
    final valueMs = position.inMilliseconds.toDouble();
    final upper = maxMs > valueMs && maxMs.isFinite
        ? maxMs
        : (valueMs > 0 ? valueMs : 1.0);
    final value = valueMs.clamp(0.0, upper);
    return Slider(
      min: 0,
      max: upper,
      value: value,
      onChanged: (v) => onSeek(Duration(milliseconds: v.toInt())),
    );
  }

  Widget _lyricRow(
    BuildContext context,
    LyricsSync lyrics,
    int index,
    int activeIndex,
  ) {
    final segment = lyrics.segments[index];
    final active = index == activeIndex;
    return ListTile(
      dense: true,
      title: Text(
        segment.text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
          color: active ? Theme.of(context).colorScheme.primary : null,
        ),
      ),
    );
  }
}
