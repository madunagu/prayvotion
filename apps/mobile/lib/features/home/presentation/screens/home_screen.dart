import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/feed_app_bar.dart';
import '../../../../core/widgets/front_to_back_sliver_list.dart';
import '../../../../core/playback/playback_actions.dart';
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

class _HomeScreenState extends ConsumerState<HomeScreen>
    with SingleTickerProviderStateMixin {
  final PageStorageBucket _bucket = PageStorageBucket();
  final Map<String, _FeedTabState> _tabs = {};
  String _selectedKey = 'all';
  String? _outgoingKey;
  int _selectedIndex = 1; // 0=profile, 1=all
  int _direction = 1; // +1 = moving to a tab on the right
  bool _tabsSeeded = false;
  bool _barOpened = false;
  late final AnimationController _tabController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  @override
  void initState() {
    super.initState();
    _tabController.value = 1.0;
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  void dispose() {
    _tabController.dispose();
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

  Future<void> _openItem(
    BuildContext context,
    TimelineItem item,
    Color color,
  ) async {
    if (item.type == 'media') {
      final map = <String, dynamic>{
        'id': item.id,
        'title': item.title,
        'thumbnail_url': item.imageUrl,
        'artists': (item.payload['artists'] as List?) ?? const [],
        ...item.payload,
      };
      await playMedia(context, ref, map);
      return;
    }
    if (mounted) context.push(item.route, extra: color.toARGB32());
  }

  void _goToTab(int index, List<String> slugs) {
    if (index < 0 || index >= slugs.length) return;
    final key = slugs[index];
    if (key == _selectedKey) return;
    final dir = index > _selectedIndex ? 1 : -1;
    setState(() {
      _outgoingKey = _selectedKey;
      _selectedKey = key;
      _selectedIndex = index;
      _direction = dir;
    });
    if (key != 'profile') _ensureTabLoaded(key);
    _tabController.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => _outgoingKey = null);
    });
  }

  Widget _buildTabPage({
    required Key key,
    required String slug,
    required List<String> slugs,
    required TabPrefetchData data,
    required Animation<double>? animation,
    required bool incoming,
  }) {
    final index = slugs.indexOf(slug);
    if (slug == 'profile') {
      return _StaggeredTabTransition(
        key: key,
        animation: animation,
        incoming: incoming,
        direction: _direction,
        child: const ProfileHomeTab(),
      );
    }
    return _FeedPage(
      key: key,
      state: _stateFor(slug),
      loaded: data.loaded,
      bucket: _bucket,
      bucketKey: 'home-$slug',
      onLoadMore: () => _loadPage(slug),
      onEnsureLoaded: () => _ensureTabLoaded(slug),
      onRefresh: () => _loadPage(slug, refresh: true),
      tabIndex: index < 0 ? 0 : index,
      onOpenItem: (item, color) => _openItem(context, item, color),
      transitionAnimation: animation,
      incoming: incoming,
      direction: _direction,
    );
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
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onHorizontalDragEnd: (details) {
                          final v = details.primaryVelocity ?? 0;
                          if (v.abs() < 300) return;
                          if (v < 0) {
                            _goToTab(_selectedIndex + 1, slugs);
                          } else {
                            _goToTab(_selectedIndex - 1, slugs);
                          }
                        },
                        child: AnimatedBuilder(
                          animation: _tabController,
                          builder: (context, _) {
                            final incoming = _buildTabPage(
                              key: ValueKey('in-$_selectedKey'),
                              slug: _selectedKey,
                              slugs: slugs,
                              data: data,
                              animation: _tabController,
                              incoming: true,
                            );
                            final outgoingKey = _outgoingKey;
                            if (outgoingKey == null ||
                                _tabController.value >= 1.0) {
                              return incoming;
                            }
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                _buildTabPage(
                                  key: ValueKey('out-$outgoingKey'),
                                  slug: outgoingKey,
                                  slugs: slugs,
                                  data: data,
                                  animation: _tabController,
                                  incoming: false,
                                ),
                                incoming,
                              ],
                            );
                          },
                        ),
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
                    onSelected: (index) => _goToTab(index, slugs),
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

Widget _staggered({
  required Animation<double>? animation,
  required bool incoming,
  required int direction,
  required int index,
  required Widget child,
}) {
  final a = animation;
  if (a == null) return child;
  // Top card starts first; lower cards start later (slower stagger).
  final step = index < 12 ? index * 0.075 : 0.75;
  final start = step.clamp(0.0, 0.72);
  final end = (start + 0.38).clamp(0.0, 1.0);
  final curve = Interval(start, end, curve: Curves.easeOutCubic);
  return AnimatedBuilder(
    animation: a,
    builder: (context, _) {
      final t = curve.transform(a.value);
      // Incoming slides in from the tab's direction; outgoing slides out in
      // the same direction so bottom cards linger while top cards move first.
      final dx = incoming ? (1.0 - t) * direction : (-t) * direction;
      return FractionalTranslation(translation: Offset(dx, 0), child: child);
    },
    child: child,
  );
}

class _StaggeredTabTransition extends StatelessWidget {
  const _StaggeredTabTransition({
    super.key,
    required this.animation,
    required this.incoming,
    required this.direction,
    required this.child,
  });

  final Animation<double>? animation;
  final bool incoming;
  final int direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = animation;
    if (a == null) return child;
    return AnimatedBuilder(
      animation: a,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(a.value);
        final dx = incoming ? (1.0 - t) * direction : (-t) * direction;
        return FractionalTranslation(translation: Offset(dx, 0), child: child);
      },
      child: child,
    );
  }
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
    required this.onOpenItem,
    this.transitionAnimation,
    this.incoming = true,
    this.direction = 1,
  });

  final _FeedTabState state;
  final bool loaded;
  final PageStorageBucket bucket;
  final String bucketKey;
  final VoidCallback onLoadMore;
  final VoidCallback onEnsureLoaded;
  final int tabIndex;
  final Future<void> Function() onRefresh;
  final Future<void> Function(TimelineItem item, Color color) onOpenItem;
  final Animation<double>? transitionAnimation;
  final bool incoming;
  final int direction;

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
        clipBehavior: Clip.none,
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
                final curved =
                    item.type == 'event' ||
                    item.type == 'post' ||
                    item.type == 'devotional' ||
                    (item.type == 'media' &&
                        (item.payload['media_type']?.toString() == 'audio' ||
                            item.payload['media_type']?.toString() == 'video'));
                final cardHeight =
                    (item.type == 'media' &&
                        item.payload['media_type']?.toString() == 'video')
                    ? 320.0
                    : 280.0;
                const overlap = 80.0;

                Widget card = RepaintBoundary(
                  key: ValueKey<String>('${item.type}:${item.id}'),
                  child: _TimelineCard(
                    isFirst: index == 0,
                    overlap: 0,
                    item: item,
                    color: cardColor,
                    onTap: () => widget.onOpenItem(item, cardColor),
                  ),
                );

                if (item.type == 'media') {
                  card = GestureDetector(
                    onLongPress: () =>
                        context.push(item.route, extra: cardColor.toARGB32()),
                    child: card,
                  );
                }

                // Deck overlap: each card keeps full size but advances layout by
                // (height - overlap), overflowing downward so the next card's top
                // sits under it. FrontToBackSliverList paints earlier cards on top.
                if (curved && !isLast) {
                  card = Align(
                    alignment: Alignment.topCenter,
                    heightFactor: (cardHeight - overlap) / cardHeight,
                    child: card,
                  );
                } else if (!curved && !isLast) {
                  card = Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: card,
                  );
                } else if (isLast) {
                  card = Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: card,
                  );
                }

                return _staggered(
                  animation: widget.transitionAnimation,
                  incoming: widget.incoming,
                  direction: widget.direction,
                  index: index,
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
    this.overlap = 40,
  });

  final TimelineItem item;
  final VoidCallback onTap;
  final Color color;
  final bool isFirst;
  final double overlap;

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

    if (item.type == 'post') {
      return CurvedPostCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
        overlap: overlap,
      );
    }
    if (item.type == 'devotional') {
      return CurvedDevotionalCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
        overlap: overlap,
      );
    }
    if (item.type == 'event') {
      return CurvedEventCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
        overlap: overlap,
      );
    }
    if (item.type == 'media' &&
        item.payload['media_type']?.toString() == 'audio') {
      return CurvedMusicCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
        overlap: overlap,
      );
    }
    if (item.type == 'media' &&
        item.payload['media_type']?.toString() == 'video') {
      return CurvedVideoCard(
        item: item,
        color: color,
        onTap: onTap,
        isFirst: isFirst,
        overlap: overlap,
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
