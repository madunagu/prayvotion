import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/timeline_item.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.item, required this.onTap});

  final TimelineItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final icon = switch (item.type) {
      'post' => CupertinoIcons.photo,
      'devotional' => CupertinoIcons.book,
      'event' => CupertinoIcons.calendar,
      _ => CupertinoIcons.music_albums,
    };

    return Padding(
      padding: EdgeInsets.only(bottom: t.spacingSm),
      child: AppCard(
        onTap: onTap,
        heroTag: 'feed-${item.id}',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 64,
                height: 64,
                child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                    ? AppNetworkImage(url: item.imageUrl!, fallbackIcon: icon)
                    : Container(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(icon),
                      ),
              ),
            ),
            SizedBox(width: t.spacingSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.type.toUpperCase(),
                    style: AppTextStyles.metadata(context),
                  ),
                  Text(item.title, style: AppTextStyles.body(context)),
                  if (item.excerpt != null && item.excerpt!.isNotEmpty)
                    Text(
                      item.excerpt!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.metadata(context),
                    ),
                  Text(
                    'why: ${item.reasons.join(', ')}',
                    style: AppTextStyles.metadata(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  List<dynamic> _feed = const [];
  List<dynamic> _categories = const [];
  String? _selectedCategory;
  String _status = 'idle'; // idle | loading | success | error | offline
  String _source = '—';
  String _error = '';

  @override
  void initState() {
    super.initState();
    final cached = ref.read(tabPrefetchProvider).data;
    if (cached.loaded) {
      setState(() {
        _feed = cached.home;
        _categories = cached.categories;
        _status = 'success';
      });
      _ensureAuth(cached);
    } else {
      _loadServerData();
      _loadCategories();
    }
  }

  Future<void> _ensureAuth(TabPrefetchData cached) async {
    final api = ref.read(apiClientProvider);
    if (!await api.isAuthenticated) {
      try {
        await api.login(devDemoEmail, devDemoPassword);
        if (mounted) setState(() => _source = api.baseUrl);
      } catch (_) {}
    }
  }

  Future<void> _loadCategories() async {
    try {
      final data = await ref.read(apiClientProvider).allCategories();
      if (mounted) setState(() => _categories = data);
    } catch (_) {}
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
      final feed = await api.timeline(category: _selectedCategory);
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
              Wrap(
                spacing: t.spacingSm,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedCategory == null,
                    onSelected: (_) {
                      setState(() => _selectedCategory = null);
                      _loadServerData();
                    },
                  ),
                  for (final raw in _categories)
                    ChoiceChip(
                      label: Text((raw is Map ? raw['name'] : raw).toString()),
                      selected:
                          _selectedCategory ==
                          (raw is Map ? raw['slug'] : raw).toString(),
                      onSelected: (_) {
                        setState(
                          () => _selectedCategory =
                              (raw is Map ? raw['slug'] : raw).toString(),
                        );
                        _loadServerData();
                      },
                    ),
                ],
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
                      for (final raw in _feed.take(20))
                        _TimelineCard(
                          item: TimelineItem.fromJson(
                            (raw as Map).cast<String, dynamic>(),
                          ),
                          onTap: () => context.push(
                            TimelineItem.fromJson(
                              raw.cast<String, dynamic>(),
                            ).route,
                          ),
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
