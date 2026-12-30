import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/feed_app_bar.dart';
import '../../../profile/presentation/screens/profile_home_tab.dart';
import '../../domain/timeline_item.dart';
import '../widgets/curved_timeline_cards.dart';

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
  bool _barOpened = false;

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



  Future<void> _handleLogout() async {
    try {
      await ref.read(apiClientProvider).logout();
    } catch (_) {}
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final prefetch = ref.read(tabPrefetchProvider);

    return PageStorage(
      bucket: _bucket,
      child: AnimatedBuilder(
        animation: prefetch.notifier,
        builder: (context, _) {
          final data = prefetch.data;
          if (data.loaded) _seedAllTab(data.home);

          final feedSlugs = [
            'all',
            ...data.categories.map(
              (c) => (c is Map ? c['slug'] : c).toString(),
            ),
          ];
          // Index 0 is the profile top tab; feed tabs follow.
          final slugs = ['profile', ...feedSlugs];
          final selectedIndex = slugs
              .indexOf(_selectedKey)
              .clamp(0, slugs.length - 1);

          final me = data.me;
          final navItems = <FeedNavItem>[
            FeedNavItem(
              key: 'all',
              title: 'All',
              icon: CupertinoIcons.home,
              color: AppAccents.forTabIndex(0),
            ),
          ];
          for (var i = 0; i < data.categories.length; i++) {
            final c = data.categories[i];
            if (c is! Map) continue;
            final slug = (c['slug'] ?? '').toString();
            final name = (c['name'] ?? '').toString();
            navItems.add(
              FeedNavItem(
                key: slug,
                title: name,
                icon: _categoryIcon(slug, name),
                color: AppAccents.forTabIndex(i + 1),
              ),
            );
          }

          final drawerLinks = <FeedDrawerLink>[
            FeedDrawerLink(
              title: 'Home',
              icon: CupertinoIcons.home,
              onTap: () => context.go('/home'),
            ),
            FeedDrawerLink(
              title: 'Search',
              icon: CupertinoIcons.search,
              onTap: () => context.go('/search'),
            ),
            FeedDrawerLink(
              title: 'Library',
              icon: CupertinoIcons.rectangle_stack,
              onTap: () => context.go('/library'),
            ),
            FeedDrawerLink(
              title: 'Ministers',
              icon: CupertinoIcons.person_2,
              onTap: () => context.go('/ministers'),
            ),
            FeedDrawerLink(
              title: 'My Uploads',
              icon: CupertinoIcons.cloud_upload,
              onTap: () => context.push('/uploads'),
            ),
            FeedDrawerLink(
              title: 'Settings',
              icon: CupertinoIcons.settings,
              onTap: () => context.push('/settings'),
            ),
          ];

          return ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Stack(
              children: [
                Column(
                  children: [
                    // Reserve the collapsed bar's height so feed content starts
                    // below it; the bar itself overlays the feed.
                    const SizedBox(height: 86),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: slugs.length,
                        onPageChanged: (index) {
                          if (_pendingPageIndex != null &&
                              index != _pendingPageIndex) {
                            return;
                          }
                          _pendingPageIndex = null;
                          final key = slugs[index];
                          setState(() => _selectedKey = key);
                          if (key != 'profile') _ensureTabLoaded(key);
                        },
                        itemBuilder: (context, index) {
                          final key = slugs[index];
                          if (key == 'profile') {
                            return const ProfileHomeTab();
                          }
                          return _FeedPage(
                            key: PageStorageKey<String>('home-$key'),
                            state: _stateFor(key),
                            loaded: data.loaded,
                            bucket: _bucket,
                            bucketKey: 'home-$key',
                            onLoadMore: () => _loadPage(key),
                            onEnsureLoaded: () => _ensureTabLoaded(key),
                            onRefresh: () => _loadPage(key, refresh: true),
                            tabIndex: index,
                          );
                        },
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  right: 0,
                  child: FeedAppBar(
                    items: navItems,
                    selectedIndex: selectedIndex,
                    onSelected: (index) {
                      if (index < 0 || index >= slugs.length) return;
                      final key = slugs[index];
                      setState(() => _selectedKey = key);
                      if (key != 'profile') _ensureTabLoaded(key);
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
                    },
                    profileName: me?['name']?.toString() ?? 'User',
                    profileImageUrl:
                        me?['avatar_url']?.toString() ??
                        me?['avatar']?.toString(),
                    drawerLinks: drawerLinks,
                    onLogout: _handleLogout,
                    opened: _barOpened,
                    onOpenedChanged: (value) =>
                        setState(() => _barOpened = value),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Icon per category slug/label, following the reference bar's icon set.
IconData _categoryIcon(String slug, String label) {
  final key = slug.toLowerCase();
  if (key.contains('prophet')) return Icons.terrain_rounded;
  if (key.contains('pray')) return Icons.groups_2_outlined;
  if (key.contains('teach') || key.contains('message')) {
    return Icons.menu_book_outlined;
  }
  if (key.contains('chant')) return Icons.music_note_outlined;
  if (key.contains('night')) return Icons.dark_mode_outlined;
  if (key.contains('conference') || key.contains('event')) {
    return CupertinoIcons.calendar;
  }
  if (key.contains('worship') || key.contains('spirit')) {
    return Icons.self_improvement_outlined;
  }
  if (key.contains('follow') || key.contains('trend')) {
    return Icons.trending_up;
  }
  if (label.toLowerCase().contains('chant')) return Icons.music_note_outlined;
  return CupertinoIcons.music_albums;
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
    required this.onRefresh,
    required this.tabIndex,
  });

  final _FeedTabState state;
  final bool loaded;
  final PageStorageBucket bucket;
  final String bucketKey;
  final VoidCallback onLoadMore;
  final VoidCallback onEnsureLoaded;
  final int tabIndex;
  final Future<void> Function() onRefresh;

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

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: CustomScrollView(
        controller: _controller,
        physics: const AlwaysScrollableScrollPhysics(),
        // scrollCacheExtent: const ScrollCacheExtent.pixels(800),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: t.spacingLg)),
          FrontToBackSliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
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
                final cardColor = AppAccents.forCard(widget.tabIndex, index);
                final isLast = index == items.length - 1;

                final card = RepaintBoundary(
                  key: ValueKey<String>('${item.type}:${item.id}'),
                  child: _TimelineCard(
                    isFirst: index == 0,
                    item: item,
                    color: cardColor,
                    onTap: () =>
                        context.push(item.route, extra: cardColor.toARGB32()),
                  ),
                );

                return isLast
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: card,
                      )
                    : Align(
                        alignment: Alignment.topCenter,
                        heightFactor: 0.78,
                        child: card,
                      );
              },
              childCount:
                  items.length +
                  (widget.state.loading || widget.state.hasMore ? 1 : 0),
              addAutomaticKeepAlives: false,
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
        ],
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({
    required this.item,
    required this.onTap,
    required this.color,
    this.isFirst = false,
  });

  final TimelineItem item;
  final VoidCallback onTap;
  final Color color;
  final bool isFirst;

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

    if (item.type == 'event') {
      return CurvedEventCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
      );
    }
    if (item.type == 'media' &&
        item.payload['media_type']?.toString() == 'audio') {
      return CurvedMusicCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
      );
    }
    if (item.type == 'media' &&
        item.payload['media_type']?.toString() == 'video') {
      return CurvedVideoCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
      );
    }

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

/// Lazy sliver list that preserves normal layout, hit-testing, and scroll
/// extents while painting visible children from last to first so earlier cards
/// overlap later cards.
class FrontToBackSliverList extends SliverMultiBoxAdaptorWidget {
  const FrontToBackSliverList({super.key, required super.delegate});

  @override
  SliverMultiBoxAdaptorElement createElement() =>
      SliverMultiBoxAdaptorElement(this);

  @override
  RenderSliverList createRenderObject(BuildContext context) {
    final element = context as SliverMultiBoxAdaptorElement;
    return _RenderFrontToBackSliverList(childManager: element);
  }
}

class _RenderFrontToBackSliverList extends RenderSliverList {
  _RenderFrontToBackSliverList({required super.childManager});

  @override
  void paint(PaintingContext context, Offset offset) {
    if (firstChild == null) return;

    final children = <RenderBox>[];
    RenderBox? child = firstChild;
    while (child != null) {
      children.add(child);
      child = childAfter(child);
    }

    for (var i = children.length - 1; i >= 0; i--) {
      final current = children[i];
      final mainAxisPos = childMainAxisPosition(current);
      final paintOffset = switch (constraints.axisDirection) {
        AxisDirection.down => Offset(offset.dx, offset.dy + mainAxisPos),
        AxisDirection.up => Offset(offset.dx, offset.dy - mainAxisPos),
        AxisDirection.right => Offset(offset.dx + mainAxisPos, offset.dy),
        AxisDirection.left => Offset(offset.dx - mainAxisPos, offset.dy),
      };
      context.paintChild(current, paintOffset);
    }
  }
}
