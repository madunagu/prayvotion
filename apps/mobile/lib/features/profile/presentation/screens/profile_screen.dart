import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    ref.read(tabPrefetchProvider).prefetch();
  }

  Future<void> _signOut() async {
    try {
      await ref.read(apiClientProvider).logout();
    } catch (_) {}
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final user = data.me;
        return CustomScrollView(
          slivers: [
            const CupertinoSliverNavigationBar(largeTitle: Text('Profile')),
            SliverPadding(
              padding: EdgeInsets.all(t.spacingMd),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (!data.loaded)
                    const Center(child: CircularProgressIndicator.adaptive()),
                  if (data.loaded && user == null) const Text('Not signed in.'),
                  if (user != null) ...[
                    AppListRow(
                      title: user['name']?.toString() ?? 'User',
                      subtitle: user['email']?.toString() ?? '',
                      leading: const CircleAvatar(
                        child: Icon(CupertinoIcons.person),
                      ),
                    ),
                    const Divider(),
                    AppListRow(
                      title: 'My Uploads',
                      subtitle: 'Drafts, processing, review status',
                      leading: const Icon(CupertinoIcons.cloud_upload),
                      onTap: () => context.push('/uploads'),
                    ),
                    AppListRow(
                      title: 'My Activity',
                      subtitle: 'Playlists, likes, downloads, history',
                      leading: const Icon(CupertinoIcons.heart),
                      onTap: () => context.go('/library'),
                    ),
                    AppListRow(
                      title: 'Preferences & Settings',
                      subtitle: 'Data saver, playback, privacy',
                      leading: const Icon(CupertinoIcons.settings),
                      onTap: () => context.push('/settings'),
                    ),
                    AppListRow(
                      title: 'Sign out',
                      leading: const Icon(CupertinoIcons.square_arrow_right),
                      onTap: _signOut,
                    ),
                  ],
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}
