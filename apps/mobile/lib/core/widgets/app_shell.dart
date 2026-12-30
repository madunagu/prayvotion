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
  NavDestination(Icons.home_rounded, Icons.home_rounded, 'Home', TabIndex.home),
  NavDestination(Icons.search_rounded, Icons.search_rounded, 'Search', TabIndex.search),
  NavDestination(Icons.library_music_rounded, Icons.library_music_rounded, 'Library', TabIndex.library),
  NavDestination(Icons.people_alt_rounded, Icons.people_alt_rounded, 'Ministers', TabIndex.ministers),
  NavDestination(Icons.settings_rounded, Icons.settings_rounded, 'Settings', TabIndex.profile),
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
    // Home, Search and Settings are always reachable: home/search are public
    // entry points, and Settings keeps account/auth access available.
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
      bottomNavigationBar: _BottomNavBar(
        destinations: visible,
        selectedIndex: safeSelected,
        onTap: (position) {
          if (position < 0 || position >= visible.length) return;
          final branch = visible[position].branchIndex;
          widget.navigationShell.goBranch(
            branch,
            initialLocation: branch == currentBranch,
          );
        },
      ),
    );
  }
}

class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onTap,
  });

  final List<NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.colorScheme.surface;
    final selectedColor = const Color(0xFF8A56AC);
    final unselectedColor = isDark ? const Color(0xFF9A8AA3) : const Color(0xFF8A7F90);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              for (var i = 0; i < destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    destination: destinations[i],
                    selected: i == selectedIndex,
                    selectedColor: selectedColor,
                    unselectedColor: unselectedColor,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? selectedColor.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(destination.icon, size: 24, color: color),
              const SizedBox(height: 4),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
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
