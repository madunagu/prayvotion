import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Discover',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Featured events, continue listening, recommendations and trending media.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () async {
              final controller = ref.read(playbackControllerProvider);
              await controller.loadQueue([
                const MediaPlaybackItem(
                  mediaId: 'sample-1',
                  title: 'Sample Worship Song',
                  artistNames: ['Sample Minister'],
                  artworkUrl: '',
                  hasAudio: true,
                  hasVideo: false,
                  sourceUrl: 'asset:sample_tone.wav',
                ),
              ]);
              await controller.play();
              if (context.mounted) context.push('/now-playing');
            },
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play sample (demo)'),
          ),
        ],
      ),
    );
  }
}
