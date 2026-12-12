import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/curved_app_bar.dart';
import '../../domain/timeline_item.dart';

/// Home feed: each category is an independent tab with its own cache and scroll
/// offset. Switching tabs never refetches; only scrolling to the bottom loads
/// the next page for that tab (plan.md §5.2.0).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final PageStorageBucket _bucket = PageStorageBucket();
  List<dynamic> _categories = const [];
  String? _selectedSlug;
  final Map<String, _FeedTabState> _tabs = {};
  bool _tabsLoaded = false;

  @override
  void initState() {
    super.initState();
    _categories = ref.read(tabPrefetchProvider).data.categories;
    _seedHomeTab();
    ref.read(tabPrefetchProvider).prefetch();
  }

  void _seedHomeTab() {
    final home = ref.read(tabPrefetchProvider).data.home;
    if (home.isEmpty) return;
    final state = _FeedTabState();
    state.items = home
        .map((e) => TimelineItem.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    state.page = 1;
    state.hasMore = home.length >= 20;
    _tabs['all'] = state;
    _tabsLoaded = true;
  }

  _FeedTabState _stateFor(String key) =>
      _tabs.putIfAbsent(key, _FeedTabState.new);

  Future<void> _loadPage(String key, {bool refresh = false}) async {
    final state = _stateFor(key);
    if (state.loading || (!refresh && !state.hasMore)) return;

    state.loading = true;
    final page = refresh ? 1 : state.page + 1;
    try {
      final category = key == 'all' ? null : key;
      final raw = await ref
          .read(apiClientProvider)
          .timeline(page: page, limit: 20, category: category);
      final incoming = raw
          .map((e) => TimelineItem.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      final merged = refresh ? incoming : [...state.items, ...incoming];
      final seen = <String>{};
      final deduped = [
        for (final item in merged)
          if (seen.add('${item.type}:${item.id}')) item,
      ];

      if (mounted) {
        setState(() {
          state.items = deduped;
          state.page = page;
          state.hasMore = incoming.length >= 20;
        });
      }
    } catch (_) {
      // Keep showing cached items; a retry tab remains available via refresh.
    } finally {
      state.loading = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _refreshSelected() async {
    await _loadPage(_selectedSlug ?? 'all', refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final accent = AppAccents.forId(_selectedSlug ?? 'home');

    return PageStorage(
      bucket: _bucket,
      child: AnimatedBuilder(
        animation: ref.read(tabPrefetchProvider).notifier,
        builder: (context, _) {
          final data = ref.read(tabPrefetchProvider).data;
          if (!_tabsLoaded && data.loaded) {
            _seedHomeTab();
            _tabsLoaded = true;
          }
          if (_categories.isEmpty) _categories = data.categories;

          final slugs = [
            'all',
            ..._categories.map((c) => (c is Map ? c['slug'] : c).toString()),
          ];
          final labels = [
            'All',
            ..._categories.map((c) => (c is Map ? c['name'] : c).toString()),
          ];
          final selectedIndex = slugs.indexOf(_selectedSlug ?? 'all');

          return CustomScrollView(
            slivers: [
              CurvedSliverAppBar(
                title: 'Home',
                accentColor: accent,
                trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: _refreshSelected,
                  child: const Icon(CupertinoIcons.refresh),
                ),
                bottom: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < slugs.length; i++)
                        Padding(
                          padding: EdgeInsets.only(right: t.spacingSm),
                          child: ChoiceChip(
                            label: Text(labels[i]),
                            selected: selectedIndex == i,
                            onSelected: (_) {
                              // Never reload on switch: each tab keeps its cache.
                              setState(
                                () => _selectedSlug = slugs[i] == 'all'
                                    ? null
                                    : slugs[i],
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _FeedSliverList(
                state: _stateFor(_selectedSlug ?? 'all'),
                loaded: data.loaded,
                bucket: _bucket,
                bucketKey: 'home-${_selectedSlug ?? 'all'}',
                onLoadMore: () => _loadPage(_selectedSlug ?? 'all'),
                onPlayDemo: _playDemo,
              ),
            ],
          );
        },
      ),
    );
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
}

class _FeedTabState {
  List<TimelineItem> items = [];
  int page = 0;
  bool hasMore = true;
  bool loading = false;
}

class _FeedSliverList extends StatefulWidget {
  const _FeedSliverList({
    required this.state,
    required this.loaded,
    required this.bucket,
    required this.bucketKey,
    required this.onLoadMore,
    required this.onPlayDemo,
  });

  final _FeedTabState state;
  final bool loaded;
  final PageStorageBucket bucket;
  final String bucketKey;
  final VoidCallback onLoadMore;
  final VoidCallback onPlayDemo;

  @override
  State<_FeedSliverList> createState() => _FeedSliverListState();
}

class _FeedSliverListState extends State<_FeedSliverList> {
  final ScrollController _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_maybeLoadMore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreOffset());
  }

  @override
  void didUpdateWidget(covariant _FeedSliverList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bucketKey != widget.bucketKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreOffset());
    }
  }

  void _restoreOffset() {
    if (!_controller.hasClients) return;
    final saved = _readBucket(widget.bucketKey);
    if (saved != null && saved > 0) {
      _controller.jumpTo(saved.clamp(0, _controller.position.maxScrollExtent));
    }
  }

  double? _readBucket(String key) {
    try {
      final value = widget.bucket.readState(context, identifier: key);
      return value is double ? value : null;
    } catch (_) {
      return null;
    }
  }

  void _maybeLoadMore() {
    if (!_controller.hasClients) return;
    if (!widget.state.hasMore || widget.state.loading) return;
    final position = _controller.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      widget.onLoadMore();
    }
    // Persist offset continuously so switching tabs restores it (plan.md §5.2.0).
    widget.bucket.writeState(
      context,
      position.pixels,
      identifier: widget.bucketKey,
    );
  }

  @override
  void dispose() {
    if (_controller.hasClients) {
      widget.bucket.writeState(
        context,
        _controller.position.pixels,
        identifier: widget.bucketKey,
      );
    }
    _controller.removeListener(_maybeLoadMore);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final items = widget.state.items;

    return SliverPadding(
      padding: EdgeInsets.all(t.spacingMd),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Personalised for you',
                        style: AppTextStyles.title(context),
                      ),
                      SizedBox(height: t.spacingSm),
                      if (!widget.loaded && items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        ),
                      if (widget.loaded && items.isEmpty)
                        const Text(
                          'Nothing here yet. Try searching or uploading.',
                        ),
                      for (final item in items)
                        _TimelineCard(
                          item: item,
                          onTap: () => context.push(
                            item.route,
                            extra: AppAccents.forId(item.id).toARGB32(),
                          ),
                        ),
                      if (widget.state.loading && items.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(
                            child: CircularProgressIndicator.adaptive(),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: t.spacingMd),
                AppSectionHeader(title: 'Try a demo'),
                AppPrimaryButton(
                  label: 'Play sample (demo)',
                  icon: CupertinoIcons.play_fill,
                  onPressed: widget.onPlayDemo,
                ),
                SizedBox(height: t.spacingLg),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.item, required this.onTap});

  final TimelineItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final accent = AppAccents.forId(item.id);
    final icon = switch (item.type) {
      'post' => CupertinoIcons.photo,
      'devotional' => CupertinoIcons.book,
      'event' => CupertinoIcons.calendar,
      _ => CupertinoIcons.music_albums,
    };

    return Padding(
      padding: EdgeInsets.only(bottom: t.spacingSm),
      child: Container(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(t.cardRadius),
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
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
                          color: accent.withValues(alpha: 0.18),
                          child: Icon(icon, color: accent),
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
                      style: AppTextStyles.metadata(
                        context,
                      ).copyWith(color: accent, fontWeight: FontWeight.w700),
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
      ),
    );
  }
}
