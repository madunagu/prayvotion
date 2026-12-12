import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/curved_app_bar.dart';
import '../../domain/timeline_item.dart';

/// Home feed. Category tabs are independent lazy feeds:
/// - switching tabs never refetches a tab that has loaded;
/// - each tab keeps its items, next page, and scroll offset;
/// - scrolling near the bottom of that tab loads its next page;
/// - swiping inside the feed (PageView) changes the category tab, not the
///   bottom-navigation destination.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final PageStorageBucket _bucket = PageStorageBucket();
  final PageController _pageController = PageController();
  final Map<String, _FeedTabState> _tabs = {};
  String _selectedKey = 'all';
  int? _pendingPageIndex;
  bool _tabsSeeded = false;

  @override
  void initState() {
    super.initState();
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  _FeedTabState _stateFor(String key) =>
      _tabs.putIfAbsent(key, _FeedTabState.new);

  void _seedAllTab(List<dynamic> home) {
    if (_tabsSeeded || home.isEmpty) return;
    final state = _stateFor('all');
    state.items = home
        .map((e) => TimelineItem.fromJson((e as Map).cast<String, dynamic>()))
        .toList();
    state.page = 1;
    state.hasMore = home.length >= 20;
    _tabsSeeded = true;
  }

  Future<void> _loadPage(String key, {bool refresh = false}) async {
    final state = _stateFor(key);
    if (state.loading) return;
    if (!refresh && !state.hasMore) return;

    state.loading = true;
    final page = refresh ? 1 : state.page + 1;
    try {
      final raw = await ref
          .read(apiClientProvider)
          .timeline(page: page, limit: 20, category: key == 'all' ? null : key);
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
      // Keep showing cached items for this tab; explicit refresh can retry.
    } finally {
      state.loading = false;
      if (mounted) setState(() {});
    }
  }

  void _ensureTabLoaded(String key) {
    final state = _stateFor(key);
    if (state.page == 0 && !state.loading) {
      _loadPage(key);
    }
  }

  void _selectTab(int index, List<String> slugs) {
    if (index < 0 || index >= slugs.length) return;
    final key = slugs[index];
    setState(() => _selectedKey = key);
    _ensureTabLoaded(key);
    if (_pageController.hasClients) {
      _pendingPageIndex = index;
      _pageController
          .animateToPage(
            index,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
          )
          .whenComplete(() {
            if (_pendingPageIndex == index) _pendingPageIndex = null;
          });
    }
  }

  Future<void> _refreshSelected() => _loadPage(_selectedKey, refresh: true);

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final prefetch = ref.read(tabPrefetchProvider);

    return PageStorage(
      bucket: _bucket,
      child: AnimatedBuilder(
        animation: prefetch.notifier,
        builder: (context, _) {
          final data = prefetch.data;
          if (data.loaded) _seedAllTab(data.home);

          final slugs = [
            'all',
            ...data.categories.map(
              (c) => (c is Map ? c['slug'] : c).toString(),
            ),
          ];
          final labels = [
            'All',
            ...data.categories.map(
              (c) => (c is Map ? c['name'] : c).toString(),
            ),
          ];
          final selectedIndex = slugs
              .indexOf(_selectedKey)
              .clamp(0, slugs.length - 1);
          final accent = AppAccents.forId(_selectedKey);

          return CustomScrollView(
            slivers: [
              CurvedSliverAppBar(
                title: 'Home',
                accentColor: accent,
                version: Object.hash(selectedIndex, slugs.length, _selectedKey),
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
                            onSelected: (_) => _selectTab(i, slugs),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: true,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: slugs.length,
                  onPageChanged: (index) {
                    // While a chip tap animates across intermediate pages, only
                    // react to the destination page; user swipes land on each page.
                    if (_pendingPageIndex != null &&
                        index != _pendingPageIndex) {
                      return;
                    }
                    _pendingPageIndex = null;
                    final key = slugs[index];
                    setState(() => _selectedKey = key);
                    _ensureTabLoaded(key);
                  },
                  itemBuilder: (context, index) {
                    final key = slugs[index];
                    return _FeedPage(
                      key: PageStorageKey<String>('home-$key'),
                      state: _stateFor(key),
                      loaded: data.loaded,
                      bucket: _bucket,
                      bucketKey: 'home-$key',
                      onLoadMore: () => _loadPage(key),
                      onEnsureLoaded: () => _ensureTabLoaded(key),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FeedTabState {
  List<TimelineItem> items = [];
  int page = 0;
  bool hasMore = true;
  bool loading = false;
}

class _FeedPage extends StatefulWidget {
  const _FeedPage({
    super.key,
    required this.state,
    required this.loaded,
    required this.bucket,
    required this.bucketKey,
    required this.onLoadMore,
    required this.onEnsureLoaded,
  });

  final _FeedTabState state;
  final bool loaded;
  final PageStorageBucket bucket;
  final String bucketKey;
  final VoidCallback onLoadMore;
  final VoidCallback onEnsureLoaded;

  @override
  State<_FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<_FeedPage>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _controller = ScrollController();
  bool _restorePending = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onEnsureLoaded();
      _restoreOffset();
    });
  }

  void _restoreOffset() {
    if (!_controller.hasClients) return;
    final saved = _readBucket(widget.bucketKey);
    if (saved != null && saved > 0) {
      _controller.jumpTo(saved.clamp(0, _controller.position.maxScrollExtent));
    }
    _restorePending = false;
  }

  double? _readBucket(String key) {
    try {
      final value = widget.bucket.readState(context, identifier: key);
      return value is double ? value : null;
    } catch (_) {
      return null;
    }
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;

    // Persist continuously so switching tabs restores the exact offset.
    widget.bucket.writeState(
      context,
      position.pixels,
      identifier: widget.bucketKey,
    );

    if (!widget.state.loading && widget.state.hasMore) {
      if (position.pixels >= position.maxScrollExtent - 200) {
        widget.onLoadMore();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _FeedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_restorePending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreOffset());
    }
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
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = tokens(context);
    final items = widget.state.items;

    return CustomScrollView(
      controller: _controller,
      // Pre-build a window of upcoming cards so flings stay smooth without
      // building the whole feed (we never iterate every item into widgets).
      cacheExtent: 800,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            t.spacingMd,
            t.spacingMd,
            t.spacingMd,
            t.spacingSm,
          ),
          sliver: SliverToBoxAdapter(
            child: Text(
              'Personalised for you',
              style: AppTextStyles.title(context),
            ),
          ),
        ),
        if (!widget.loaded && items.isEmpty && widget.state.page == 0)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator.adaptive()),
            ),
          ),
        if (widget.loaded && items.isEmpty && widget.state.page > 0)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Nothing here yet. Try searching or uploading.'),
            ),
          ),
        // Lazy list: only visible (+ cacheExtent) cards are built. Item data is
        // cached in _FeedTabState, so leaving/returning never refetches or spins.
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
          sliver: SliverList.builder(
            addAutomaticKeepAlives: false,
            itemCount:
                items.length +
                (widget.state.loading || widget.state.hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= items.length) {
                return Padding(
                  padding: EdgeInsets.symmetric(vertical: t.spacingMd),
                  child: widget.state.loading
                      ? const Center(
                          child: CircularProgressIndicator.adaptive(),
                        )
                      : Text(
                          'You are all caught up.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.metadata(context),
                        ),
                );
              }
              final item = items[index];
              return RepaintBoundary(
                key: ValueKey<String>('${item.type}:${item.id}'),
                child: _TimelineCard(
                  item: item,
                  onTap: () => context.push(
                    item.route,
                    extra: AppAccents.forId(item.id).toARGB32(),
                  ),
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: t.spacingLg)),
      ],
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
