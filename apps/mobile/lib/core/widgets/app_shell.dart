import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../playback/playback_state.dart';
import '../playback/playback_providers.dart';

/// Five stable destinations. Upload lives under Profile → My Uploads (plan §5.2).
const _destinations = [
  NavDestination(Icons.home_outlined, 'Home'),
  NavDestination(Icons.search, 'Search'),
  NavDestination(Icons.library_music_outlined, 'Library'),
  NavDestination(Icons.front_hand_outlined, 'Ministers'),
  NavDestination(Icons.person_outline, 'Profile'),
];

class NavDestination {
  const NavDestination(this.icon, this.label);
  final IconData icon;
  final String label;
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playback = ref.watch(playbackStateProvider).value;
    final hasSession = playback?.current != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(child: navigationShell),
            if (hasSession) _MiniPlayer(playback: playback!),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          for (final destination in _destinations)
            NavigationDestination(
              icon: Icon(destination.icon),
              label: destination.label,
            ),
        ],
      ),
    );
  }
}

class _MiniPlayer extends ConsumerWidget {
  const _MiniPlayer({required this.playback});

  final PlaybackState playback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(playbackControllerProvider);
    return Semantics(
      label: 'Mini player: ${playback.current?.title ?? ''}',
      child: ListTile(
        leading: const Icon(Icons.album),
        title: Text(playback.current?.title ?? ''),
        subtitle: Text(playback.current?.artistNames.join(', ') ?? ''),
        trailing: IconButton(
          tooltip: playback.snapshot.isPlaying ? 'Pause' : 'Play',
          icon: Icon(
            playback.snapshot.isPlaying ? Icons.pause : Icons.play_arrow,
          ),
          onPressed: controller.togglePlay,
        ),
        onTap: () => context.push('/now-playing'),
      ),
    );
  }
}
