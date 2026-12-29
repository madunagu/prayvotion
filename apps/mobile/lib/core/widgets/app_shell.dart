import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_tokens.dart';
import '../navigation/tab_prefetch.dart';
import '../playback/playback_providers.dart';
import '../playback/playback_state.dart';
import 'app_network_image.dart';

const _destinations = [
  NavDestination(
    CupertinoIcons.house,
    CupertinoIcons.house_fill,
    'Home',
    TabIndex.home,
  ),
  NavDestination(
    CupertinoIcons.search,
    CupertinoIcons.search,
    'Search',
    TabIndex.search,
  ),
  NavDestination(
    CupertinoIcons.rectangle_stack,
    CupertinoIcons.rectangle_stack_fill,
    'Library',
    TabIndex.library,
  ),
  NavDestination(
    CupertinoIcons.person_2,
    CupertinoIcons.person_2_fill,
    'Ministers',
    TabIndex.ministers,
  ),
  NavDestination(
    CupertinoIcons.person,
    CupertinoIcons.person_fill,
    'Profile',
    TabIndex.profile,
  ),
];

class NavDestination {
  const NavDestination(
    this.icon,
    this.activeIcon,
    this.label,
    this.branchIndex,
  );
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int branchIndex;
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final ValueNotifier<TabPrefetchData> _prefetchNotifier;

  @override
  void initState() {
    super.initState();
    // Warm every destination's first page once; tabs switch instantly.
    final prefetch = ref.read(tabPrefetchProvider);
    _prefetchNotifier = prefetch.notifier;
    prefetch.prefetch().then((_) {
      if (mounted) setState(() {});
    });
    _prefetchNotifier.addListener(_onPrefetchChanged);
  }

  void _onPrefetchChanged() {
    if (mounted) setState(() {});
  }

  List<NavDestination> _visibleDestinations(TabPrefetchData data) {
    final visible = data.loaded
        ? _destinations.where((d) => data.hasContent(d.branchIndex)).toList()
        : List<NavDestination>.from(_destinations);
    // Home, Search and Profile are always reachable: home/search are the
    // public entry points, and Profile is where guests sign in (plan §1.2).
    // Hiding Profile for empty/guest data would lock guests out of auth.
    for (final always in [TabIndex.home, TabIndex.search, TabIndex.profile]) {
      if (!visible.any((d) => d.branchIndex == always)) {
        visible.add(_destinations.firstWhere((d) => d.branchIndex == always));
      }
    }
    visible.sort((a, b) => a.branchIndex.compareTo(b.branchIndex));
    return visible;
  }

  @override
  void dispose() {
    _prefetchNotifier.removeListener(_onPrefetchChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(playbackStateProvider).value;
    final hasSession = playback?.current != null;
    final t = tokens(context);
    final reduced = MediaQuery.of(context).disableAnimations;
    final data = ref.watch(tabPrefetchProvider).data;

    // Hide destinations with no content once prefetch has completed. Profile is
    // always kept so the user can access account/settings even with empty data.
    final visible = _visibleDestinations(data);
    final visibleBranches = visible.map((d) => d.branchIndex).toList();
    final currentBranch = widget.navigationShell.currentIndex;
    final selected = visibleBranches.indexOf(currentBranch);
    final safeSelected = selected >= 0 ? selected : 0;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: reduced ? Duration.zero : t.fast,
                switchInCurve: t.curve,
                child: widget.navigationShell,
              ),
            ),
            if (hasSession) _MiniPlayer(playback: playback!),
          ],
        ),
      ),
      bottomNavigationBar: CupertinoTabBar(
        currentIndex: safeSelected,
        onTap: (position) {
          if (position < 0 || position >= visible.length) return;
          final branch = visible[position].branchIndex;
          widget.navigationShell.goBranch(
            branch,
            initialLocation: branch == currentBranch,
          );
        },
        items: [
          for (final destination in visible)
            BottomNavigationBarItem(
              icon: Icon(destination.icon),
              activeIcon: Icon(destination.activeIcon),
              label: destination.label,
            ),
        ],
      ),
    );
  }
}

/// Global mini-player above the tab bar; linear progress + animated play/pause.
class _MiniPlayer extends ConsumerWidget {
  const _MiniPlayer({required this.playback});

  final PlaybackState playback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playbackControllerProvider);
    final t = tokens(context);
    final reduced = MediaQuery.of(context).disableAnimations;
    final duration = playback.snapshot.duration.inMilliseconds;
    final progress = duration > 0
        ? (playback.snapshot.position.inMilliseconds / duration).clamp(0.0, 1.0)
        : 0.0;

    return Semantics(
      label: 'Mini player: ${playback.current?.title ?? ''}',
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 2,
              child: LinearProgressIndicator(value: progress),
            ),
            ListTile(
              minTileHeight: t.tileMinHeight,
              leading: Hero(
                tag: 'artwork-${playback.current?.mediaId}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child:
                        (playback.current?.artworkUrl.trim().isNotEmpty ??
                            false)
                        ? AppNetworkImage(
                            url: playback.current!.artworkUrl.trim(),
                            fallbackIcon: CupertinoIcons.music_albums,
                          )
                        : const Icon(CupertinoIcons.music_albums, size: 28),
                  ),
                ),
              ),
              title: Text(playback.current?.title ?? ''),
              subtitle: Text(playback.current?.artistNames.join(', ') ?? ''),
              trailing: AnimatedScale(
                scale: playback.snapshot.isPlaying ? 1.08 : 1.0,
                duration: reduced ? Duration.zero : t.fast,
                curve: t.curve,
                child: IconButton(
                  tooltip: playback.snapshot.isPlaying ? 'Pause' : 'Play',
                  icon: Icon(
                    playback.snapshot.isPlaying
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                  ),
                  onPressed: controller.togglePlay,
                ),
              ),
              onTap: () => context.push('/now-playing'),
            ),
          ],
        ),
      ),
    );
  }
}
