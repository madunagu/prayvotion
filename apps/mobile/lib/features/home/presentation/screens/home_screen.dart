import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/widgets/app_widgets.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<dynamic> _feed = const [];
  String _status = 'idle'; // idle | loading | success | error | offline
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
      if (!await api.isAuthenticated) {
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
          _status = error.toString().contains('Cannot reach')
              ? 'offline'
              : 'error';
          _error = '$error';
        });
      }
    }
  }

  Future<void> _playDemo() async {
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
    if (mounted) context.push('/now-playing');
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return CustomScrollView(
      slivers: [
        CupertinoSliverNavigationBar(
          largeTitle: const Text('Home'),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _loadServerData,
            child: const Icon(CupertinoIcons.refresh),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.all(t.spacingMd),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              AppSectionHeader(
                title: 'Discover',
                action: Text(
                  'Server: $_source',
                  style: AppTextStyles.metadata(context),
                ),
              ),
              SizedBox(height: t.spacingSm),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personalised for you',
                      style: AppTextStyles.title(context),
                    ),
                    SizedBox(height: t.spacingSm),
                    if (_status == 'success')
                      for (final item in _feed.take(10))
                        AppListRow(
                          title: item is Map
                              ? (item['title']?.toString() ?? 'Untitled')
                              : '$item',
                          subtitle: item is Map
                              ? 'why: ${(item['reasons'] as List?)?.join(", ") ?? "—"}'
                              : null,
                          heroTag: item is Map
                              ? 'feed-${item['media_id']}'
                              : null,
                          onTap: item is Map && item['media_id'] != null
                              ? () => context.push('/media/${item['media_id']}')
                              : null,
                        ),
                    if (_status != 'success' || _feed.isEmpty)
                      AppAsyncState(
                        status: _status,
                        error: _error,
                        onRetry: _loadServerData,
                        emptyMessage: 'Server feed is empty.',
                      ),
                  ],
                ),
              ),
              SizedBox(height: t.spacingMd),
              AppSectionHeader(title: 'Try a demo'),
              AppPrimaryButton(
                label: 'Play sample (demo)',
                icon: CupertinoIcons.play_fill,
                onPressed: _playDemo,
              ),
              SizedBox(height: t.spacingLg),
            ]),
          ),
        ),
      ],
    );
  }
}
