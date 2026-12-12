import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/timeline_item.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    // The shell owns prefetching. Never start a per-tab load here; the screen only
    // reads the shared cache so switching back does not show a spin state.
    ref.read(tabPrefetchProvider).prefetch();
  }

  Future<void> _refresh() =>
      ref.read(tabPrefetchProvider).prefetch(force: true);

  Future<void> _playDemo() async {
    final controller = ref.read(playbackControllerProvider);
    await controller.loadQueue([
      const MediaPlaybackItem(
        mediaId: 'sample-1',
        title: 'Sample Worship Song',
        artistNames: ['Sample Minister'],
        artworkUrl: '',
        hasAudio: true,
        hasVideo: false,
        sourceUrl: 'asset:sample_tone.wav',
      ),
    ]);
    await controller.play();
    if (mounted) context.push('/now-playing');
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final items = _selectedCategory == null
            ? data.home
            : data.home.where((raw) {
                if (raw is! Map) return false;
                final cats = (raw['categories'] as List?) ?? const [];
                return cats.contains(_selectedCategory);
              }).toList();

        return CustomScrollView(
          slivers: [
            CupertinoSliverNavigationBar(
              largeTitle: const Text('Home'),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _refresh,
                child: const Icon(CupertinoIcons.refresh),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.all(t.spacingMd),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  AppSectionHeader(
                    title: 'Discover',
                    action: Text(
                      prefetch.data.loaded ? 'Ready' : 'Warming…',
                      style: AppTextStyles.metadata(context),
                    ),
                  ),
                  SizedBox(height: t.spacingSm),
                  Wrap(
                    spacing: t.spacingSm,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                      for (final raw in data.categories.take(8))
                        ChoiceChip(
                          label: Text(
                            (raw is Map ? raw['name'] : raw).toString(),
                          ),
                          selected:
                              _selectedCategory ==
                              (raw is Map ? raw['slug'] : raw).toString(),
                          onSelected: (_) => setState(
                            () => _selectedCategory =
                                (raw is Map ? raw['slug'] : raw).toString(),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: t.spacingSm),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Personalised for you',
                          style: AppTextStyles.title(context),
                        ),
                        SizedBox(height: t.spacingSm),
                        if (!data.loaded)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: CircularProgressIndicator.adaptive(),
                            ),
                          ),
                        if (data.loaded && items.isEmpty)
                          const Text(
                            'Nothing here yet. Try searching or uploading.',
                          ),
                        for (final raw in items.take(20))
                          _TimelineCard(
                            item: TimelineItem.fromJson(
                              (raw as Map).cast<String, dynamic>(),
                            ),
                            onTap: () {
                              final item = TimelineItem.fromJson(
                                raw.cast<String, dynamic>(),
                              );
                              context.push(item.route);
                            },
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: t.spacingMd),
                  AppSectionHeader(title: 'Try a demo'),
                  AppPrimaryButton(
                    label: 'Play sample (demo)',
                    icon: CupertinoIcons.play_fill,
                    onPressed: _playDemo,
                  ),
                  SizedBox(height: t.spacingLg),
                ]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.item, required this.onTap});

  final TimelineItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final icon = switch (item.type) {
      'post' => CupertinoIcons.photo,
      'devotional' => CupertinoIcons.book,
      'event' => CupertinoIcons.calendar,
      _ => CupertinoIcons.music_albums,
    };

    return Padding(
      padding: EdgeInsets.only(bottom: t.spacingSm),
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
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(icon),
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
                    style: AppTextStyles.metadata(context),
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
    );
  }
}
