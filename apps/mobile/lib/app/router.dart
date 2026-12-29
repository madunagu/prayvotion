import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_session.dart';
import '../core/widgets/app_shell.dart';
import '../features/authentication/presentation/screens/auth_screen.dart';
import '../features/events/presentation/screens/event_detail_screen.dart';
import '../features/home/presentation/screens/devotional_detail_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/home/presentation/screens/post_detail_screen.dart';
import '../features/library/presentation/screens/library_screen.dart';
import '../features/ministers/presentation/screens/minister_detail_screen.dart';
import '../features/ministers/presentation/screens/ministers_screen.dart';
import '../features/player/presentation/screens/media_detail_screen.dart';
import '../features/player/presentation/screens/now_playing_screen.dart';
import '../features/player/presentation/screens/queue_screen.dart';
import '../features/playlists/presentation/screens/playlist_detail_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/uploads/presentation/screens/my_uploads_screen.dart';
import '../features/uploads/presentation/screens/submission_editor_screen.dart';

/// Routes that require a signed-in user (plan §1.2). Guests browse public
/// Home/Search/Ministers/Media and may open the Library/Profile tabs, which
/// show an in-screen sign-in prompt; owned-content deep links redirect here.
const _protectedPrefixes = ['/uploads', '/playlists', '/submissions'];

bool _isProtected(String location) =>
    _protectedPrefixes.any((p) => location == p || location.startsWith('$p/'));

/// Accent colour passed via router `extra` from feed cards (upstream design).
Color? colorFromExtra(GoRouterState state) {
  final extra = state.extra;
  return extra is int ? Color(extra) : null;
}

/// Independent navigation stacks per destination preserve each tab's route,
/// scroll position and state (plan §5.2). Now Playing is a separate root route.
/// The [session] drives splash → guest/authenticated redirects.
GoRouter createAppRouter(AuthSession session) {
  // Per-router key: a global key collides when a second app/router is
  // created in the same process (tests, hot restart edge cases).
  final rootNavigatorKey = GlobalKey<NavigatorState>();
  // Cold-start deep link requested while the token is still restoring;
  // replayed once bootstrap completes instead of dropping to Home.
  String? pendingLocation;
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (context, state) {
      final auth = session.state;
      final location = state.matchedLocation;
      if (auth.status == AuthStatus.unknown) {
        if (location != '/splash') {
          pendingLocation = state.uri.toString();
          return '/splash';
        }
        return null;
      }
      if (location == '/splash') {
        final target = pendingLocation ?? '/home';
        pendingLocation = null;
        return target;
      }
      if (!auth.isAuthenticated && _isProtected(location)) {
        final from = Uri.encodeComponent(state.uri.toString());
        return '/auth?from=$from';
      }
      if (auth.isAuthenticated && location == '/auth') {
        final from = state.uri.queryParameters['from'];
        return (from != null && from.isNotEmpty && from != '/auth')
            ? from
            : '/home';
      }
      return null;
    },
    errorBuilder: (context, state) => const _NotFoundScreen(),
    routes: [
      GoRoute(
        path: '/splash',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/auth',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: AuthScreen(from: state.uri.queryParameters['from']),
        ),
      ),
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
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 380),
          child: const NowPlayingScreen(),
          transitionsBuilder: (context, animation, secondary, child) {
            // Collapse the hero/sheet down toward the bottom on pop (and expand
            // back on push), landing on the current playlist / mini-player.
            final t = Curves.easeInOutCubic.transform(animation.value);
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(animation),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Transform.scale(
                  scale: 0.82 + 0.18 * t,
                  child: Opacity(
                    opacity: 0.15 + 0.85 * t,
                    child: ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(32 * (1 - t)),
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      GoRoute(
        path: '/now-playing/queue',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            CupertinoPage(key: state.pageKey, child: const QueueScreen()),
      ),
      GoRoute(
        path: '/media/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          child: MediaDetailScreen(
            id: state.pathParameters['id'] ?? '',
            initialPositionMs: int.tryParse(
              state.uri.queryParameters['t'] ?? '',
            ),
            accentColor: colorFromExtra(state),
          ),
        ),
      ),
      GoRoute(
        path: '/playlists/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          child: PlaylistDetailScreen(id: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/ministers/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          child: MinisterDetailScreen(id: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/events/:id',
        parentNavigatorKey: rootNavigatorKey,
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
        parentNavigatorKey: rootNavigatorKey,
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
        parentNavigatorKey: rootNavigatorKey,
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
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            CupertinoPage(key: state.pageKey, child: const MyUploadsScreen()),
      ),
      GoRoute(
        path: '/submissions/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CupertinoPage(
          key: state.pageKey,
          child: SubmissionEditorScreen(id: state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            CupertinoPage(key: state.pageKey, child: const SettingsScreen()),
      ),
    ],
  );
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const CupertinoPageScaffold(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Prayvotion',
              style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 16),
            CupertinoActivityIndicator(),
          ],
        ),
      ),
    );
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This page could not be found.'),
            const SizedBox(height: 12),
            CupertinoButton.filled(
              onPressed: () => context.go('/home'),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    );
  }
}
