import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_tokens.dart';
import '../playback/playback_providers.dart';
import '../playback/playback_state.dart';

/// Five stable destinations. Upload lives under Profile → My Uploads (plan §5.2).
const _destinations = [
  NavDestination(CupertinoIcons.house, CupertinoIcons.house_fill, 'Home'),
  NavDestination(CupertinoIcons.search, CupertinoIcons.search, 'Search'),
  NavDestination(
    CupertinoIcons.rectangle_stack,
    CupertinoIcons.rectangle_stack_fill,
    'Library',
  ),
  NavDestination(
    CupertinoIcons.person_2,
    CupertinoIcons.person_2_fill,
    'Ministers',
  ),
  NavDestination(CupertinoIcons.person, CupertinoIcons.person_fill, 'Profile'),
];

class NavDestination {
  const NavDestination(this.icon, this.activeIcon, this.label);
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(playbackStateProvider).value;
    final hasSession = playback?.current != null;
    final t = tokens(context);
    final reduced = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: reduced ? Duration.zero : t.fast,
                switchInCurve: t.curve,
                child: navigationShell,
              ),
            ),
            if (hasSession) _MiniPlayer(playback: playback!),
          ],
        ),
      ),
      bottomNavigationBar: CupertinoTabBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        items: [
          for (final destination in _destinations)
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

/// Global mini-player above the tab bar; linear progress + spring play/pause.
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
                child: CircleAvatar(
                  child: Icon(CupertinoIcons.music_albums, size: 18),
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
