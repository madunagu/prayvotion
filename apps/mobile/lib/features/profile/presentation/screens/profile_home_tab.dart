import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/curved_feed_card.dart';

/// Profile page shown as the first top tab on Home.
/// Cover photo + gradient, name/email, action buttons, then my posts.
class ProfileHomeTab extends ConsumerStatefulWidget {
  const ProfileHomeTab({super.key});

  @override
  ConsumerState<ProfileHomeTab> createState() => _ProfileHomeTabState();
}

class _ProfileHomeTabState extends ConsumerState<ProfileHomeTab> {
  List<dynamic> _posts = const [];
  bool _loadingPosts = false;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    if (_loadingPosts) return;
    _loadingPosts = true;
    try {
      final me = ref.read(tabPrefetchProvider).data.me;
      final raw = await ref.read(apiClientProvider).timeline(page: 1, limit: 30);
      final myId = me?['id']?.toString();
      final posts = raw.where((e) {
        if (e is! Map) return false;
        final type = e['type']?.toString();
        if (type != 'post') return false;
        if (myId == null || myId.isEmpty) return true;
        final owner = (e['owner_id'] ?? e['user_id'] ?? e['author_id'] ?? '').toString();
        return owner.isEmpty || owner == myId;
      }).toList();
      if (mounted) setState(() => _posts = posts);
    } catch (_) {
      // keep empty
    } finally {
      _loadingPosts = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefetch = ref.read(tabPrefetchProvider);
    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final user = data.me;
        final name = user?['name']?.toString() ?? 'Your profile';
        final email = user?['email']?.toString() ?? 'Sign in to see your profile';
        final avatar = (user?['avatar_url'] ?? user?['avatar'] ?? '').toString();
        final cover = (user?['cover_url'] ?? user?['cover_photo_url'] ?? avatar).toString();

        return RefreshIndicator(
          onRefresh: () async {
            await ref.read(tabPrefetchProvider).prefetch(force: true);
            await _loadPosts();
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _CoverHeader(
                  coverUrl: cover,
                  name: name,
                  email: email,
                  onNotifications: () => context.push('/settings'),
                  onMessages: () => context.push('/settings'),
                  onSettings: () => context.push('/settings'),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                sliver: SliverToBoxAdapter(
                  child: Text(
                    'My posts',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Montserrat',
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              if (_posts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      user == null
                          ? 'Sign in to see your posts.'
                          : 'No posts yet.',
                      style: AppTextStyles.metadata(context),
                    ),
                  ),
                )
              else
                SliverList.builder(
                  itemCount: _posts.length,
                  itemBuilder: (context, index) {
                    final raw = _posts[index];
                    if (raw is! Map) return const SizedBox.shrink();
                    final item = raw.cast<String, dynamic>();
                    final title = (item['title'] ?? item['name'] ?? 'Post').toString();
                    final body = (item['body'] ?? item['excerpt'] ?? '').toString();
                    final imageUrl = (item['cover_image_url'] ?? item['thumbnail_url'] ?? '').toString();
                    final id = (item['id'] ?? '').toString();
                    final color = AppAccents.forId(id.isEmpty ? title : id);
                    return CurvedFeedCard(
                      isFirst: index == 0,
                      height: 220,
                      color: color,
                      backgroundImageUrl: imageUrl.isEmpty ? null : imageUrl,
                      onTap: id.isEmpty ? null : () => context.push('/posts/$id'),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 24, bottom: 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                fontFamily: 'Montserrat',
                              ),
                            ),
                            if (body.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xD9FFFFFF),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    );
  }
}

class _CoverHeader extends StatelessWidget {
  const _CoverHeader({
    required this.coverUrl,
    required this.name,
    required this.email,
    required this.onNotifications,
    required this.onMessages,
    required this.onSettings,
  });

  final String coverUrl;
  final String name;
  final String email;
  final VoidCallback onNotifications;
  final VoidCallback onMessages;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 320 + top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (coverUrl.isNotEmpty)
            AppNetworkImage(
              url: coverUrl,
              fit: BoxFit.cover,
              fallbackIcon: CupertinoIcons.person_fill,
            )
          else
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF8A56AC), Color(0xFF352641)],
                ),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.45, 1.0],
                colors: [Color(0x33000000), Color(0x33000000), Color(0xD9000000)],
              ),
            ),
          ),
          Positioned(
            top: top + 12,
            right: 16,
            child: Row(
              children: [
                _ActionIcon(icon: CupertinoIcons.bell, onTap: onNotifications),
                const SizedBox(width: 8),
                _ActionIcon(icon: CupertinoIcons.chat_bubble, onTap: onMessages),
                const SizedBox(width: 8),
                _ActionIcon(icon: CupertinoIcons.settings, onTap: onSettings),
              ],
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: Colors.white,
                    fontFamily: 'Montserrat',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black26,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
