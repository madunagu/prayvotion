import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/app_shell.dart';
import '../features/home/presentation/screens/devotional_detail_screen.dart';
import '../features/events/presentation/screens/event_detail_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/home/presentation/screens/post_detail_screen.dart';
import '../features/library/presentation/screens/library_screen.dart';
import '../features/ministers/presentation/screens/ministers_screen.dart';
import '../features/player/presentation/screens/media_detail_screen.dart';
import '../features/player/presentation/screens/now_playing_screen.dart';
import '../features/player/presentation/screens/queue_screen.dart';
import '../features/playlists/presentation/screens/playlist_detail_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/uploads/presentation/screens/my_uploads_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Independent navigation stacks per destination preserve each tab's route,
/// scroll position and state (plan §5.2). Now Playing is a separate root route.
Color? colorFromExtra(GoRouterState state) {
  final extra = state.extra;
  return extra is int ? Color(extra) : null;
}

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      pageBuilder: (context, state, navigationShell) => NoTransitionPage(
        key: state.pageKey,
        child: AppShell(key: state.pageKey, navigationShell: navigationShell),
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => const SearchScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/library',
              builder: (context, state) => const LibraryScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/ministers',
              builder: (context, state) => const MinistersScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/now-playing',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        fullscreenDialog: true,
        child: const NowPlayingScreen(),
      ),
    ),
    GoRoute(
      path: '/now-playing/queue',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          CupertinoPage(key: state.pageKey, child: const QueueScreen()),
    ),
    GoRoute(
      path: '/media/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: MediaDetailScreen(
          id: state.pathParameters['id'] ?? '',
          initialPositionMs: int.tryParse(state.uri.queryParameters['t'] ?? ''),
          accentColor: colorFromExtra(state),
        ),
      ),
    ),
    GoRoute(
      path: '/playlists/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: PlaylistDetailScreen(id: state.pathParameters['id'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/events/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: EventDetailScreen(
          id: state.pathParameters['id'] ?? '',
          accentColor: colorFromExtra(state),
        ),
      ),
    ),
    GoRoute(
      path: '/posts/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: PostDetailScreen(
          id: state.pathParameters['id'] ?? '',
          accentColor: colorFromExtra(state),
        ),
      ),
    ),
    GoRoute(
      path: '/devotionals/:id',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) => CupertinoPage(
        key: state.pageKey,
        child: DevotionalDetailScreen(
          id: state.pathParameters['id'] ?? '',
          accentColor: colorFromExtra(state),
        ),
      ),
    ),
    GoRoute(
      path: '/uploads',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          CupertinoPage(key: state.pageKey, child: const MyUploadsScreen()),
    ),
    GoRoute(
      path: '/settings',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          CupertinoPage(key: state.pageKey, child: const SettingsScreen()),
    ),
  ],
);
