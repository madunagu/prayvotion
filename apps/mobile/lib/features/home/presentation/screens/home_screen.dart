import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<dynamic> _feed = const [];
  String _status = 'idle'; // idle | loading | success | error
  String _source = '—';
  String _error = '';

  @override
  void initState() {
    super.initState();
    _loadServerData();
  }

  Future<void> _loadServerData() async {
    final api = ref.read(apiClientProvider);
    setState(() {
      _status = 'loading';
      _error = '';
    });
    try {
      final signedIn = await api.isAuthenticated;
      if (!signedIn) {
        await api.login(devDemoEmail, devDemoPassword);
      }
      final feed = await api.home();
      if (mounted) {
        setState(() {
          _feed = feed;
          _status = 'success';
          _source = api.baseUrl;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = 'error';
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Server: $_source', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 8),
                if (_status == 'loading') const Text('Loading server feed…'),
                if (_status == 'error') ...[
                  Text(
                    'Error: $_error',
                    style: const TextStyle(color: Colors.red),
                  ),
                  TextButton(
                    onPressed: _loadServerData,
                    child: const Text('Retry'),
                  ),
                ],
                if (_status == 'success' && _feed.isEmpty)
                  const Text('Server feed is empty.'),
                if (_status == 'success')
                  for (final item in _feed.take(10))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item is Map
                            ? (item['title']?.toString() ?? 'Untitled')
                            : '$item',
                      ),
                      subtitle: Text(
                        item is Map
                            ? 'reasons: ${(item['reasons'] as List?)?.join(", ") ?? "—"}'
                            : '',
                      ),
                      onTap: item is Map && item['media_id'] != null
                          ? () => context.push('/media/${item['media_id']}')
                          : null,
                    ),
              ],
            ),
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
