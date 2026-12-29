import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/design/design_system.dart';
import '../../../../core/playback/playback_actions.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/playback_state.dart';
import '../../../../core/playback/unified_media_player.dart';

/// Playlist tracks with two nested-scroll surfaces: the track list and the
/// currently-playing dock. Overscroll at the list edges (or a drag on the dock)
/// moves between them like a bottom sheet, so switching is one gesture (plan §5.2).
class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  Map<String, dynamic>? _playlist;
  String _status = 'loading';
  bool _playerExpanded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).playlist(widget.id);
      if (mounted) {
        setState(() {
          _playlist = data;
          _status = 'success';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'error');
    }
  }

  List<MediaPlaybackItem> _buildQueue(List<dynamic> items) => items
      .whereType<Map>()
      .map(
        (item) => MediaPlaybackItem(
          mediaId: (item['media_id'] ?? item['id'] ?? '').toString(),
          title: (item['title'] ?? 'Untitled').toString(),
          artistNames: ((item['artists'] as List?) ?? [])
              .map(artistName)
              .where((name) => name.isNotEmpty)
              .toList(),
          artworkUrl: artworkUrlOf(item.cast<String, dynamic>()),
          hasAudio: (item['media_type']?.toString() ?? 'audio') != 'video',
          hasVideo: item['media_type']?.toString() == 'video',
        ),
      )
      .toList();

  Future<void> _playAt(int index, List<MediaPlaybackItem> queue) async {
    final controller = ref.read(playbackControllerProvider);
    await controller.loadQueue(queue, startIndex: index);
    await controller.play();
  }

  void _onOverscroll(OverscrollNotification notification) {
    // At the bottom, dragging further up reveals the current track; at the top,
    // dragging down returns to the list. Mirrors a bottom-sheet interaction.
    if (notification.overscroll > 0 &&
        notification.metrics.pixels >= notification.metrics.maxScrollExtent) {
      if (!_playerExpanded) {
        setState(() => _playerExpanded = true);
      }
    } else if (notification.overscroll < 0 &&
        notification.metrics.pixels <= 0) {
      if (_playerExpanded) {
        setState(() => _playerExpanded = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final playbackState = ref.watch(playbackStateProvider).value;

    if (_status == 'loading') {
      return const CupertinoPageScaffold(
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_status == 'error' || _playlist == null) {
      return const CupertinoPageScaffold(
        child: Center(child: Text('Could not load playlist.')),
      );
    }

    final rawItems = (_playlist!['items'] as List?) ?? const [];
    final queue = _buildQueue(rawItems);
    final currentId = playbackState?.current?.mediaId;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text((_playlist!['title'] ?? 'Playlist').toString()),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => context.push('/now-playing'),
          child: const Icon(CupertinoIcons.music_note_list),
        ),
      ),
      child: Stack(
        children: [
          NotificationListener<OverscrollNotification>(
            onNotification: (notification) {
              _onOverscroll(notification);
              return true;
            },
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.all(t.spacingMd),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (_playlist!['description'] ?? '').toString(),
                          style: AppTextStyles.body(context),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${queue.length} tracks · swipe past the ends for the player',
                          style: AppTextStyles.metadata(context),
                        ),
                        if (queue.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: AppPrimaryButton(
                              label: 'Play all',
                              icon: CupertinoIcons.play_fill,
                              onPressed: () => _playAt(0, queue),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverList.builder(
                  itemCount: queue.length,
                  itemBuilder: (context, index) {
                    final item = queue[index];
                    final active = item.mediaId == currentId;
                    return AnimatedContainer(
                      duration: t.medium,
                      curve: t.curve,
                      decoration: BoxDecoration(
                        color: active
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: AppListRow(
                        title: '${index + 1}. ${item.title}',
                        subtitle: item.artistNames.join(', '),
                        leading: Icon(
                          active
                              ? CupertinoIcons.play_fill
                              : CupertinoIcons.music_note,
                        ),
                        onTap: () => _playAt(index, queue),
                      ),
                    );
                  },
                ),
                // Tail spacer so the dock never covers the last track.
                SliverToBoxAdapter(child: SizedBox(height: 120 + t.spacingLg)),
              ],
            ),
          ),
          if (playbackState?.current != null)
            AnimatedPositioned(
              duration: t.medium,
              curve: t.curve,
              left: 0,
              right: 0,
              bottom: _playerExpanded ? 0 : t.spacingMd,
              child: _NowPlayingDock(
                state: playbackState!,
                expanded: _playerExpanded,
                onToggle: () =>
                    setState(() => _playerExpanded = !_playerExpanded),
                onOpenFull: () => context.push('/now-playing'),
              ),
            ),
        ],
      ),
    );
  }
}

class _NowPlayingDock extends ConsumerWidget {
  const _NowPlayingDock({
    required this.state,
    required this.expanded,
    required this.onToggle,
    required this.onOpenFull,
  });

  final PlaybackState state;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onOpenFull;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = tokens(context);
    final controller = ref.read(playbackControllerProvider);

    return GestureDetector(
      onVerticalDragUpdate: (details) {
        if (details.primaryDelta != null &&
            details.primaryDelta! < -8 &&
            !expanded) {
          onToggle();
        }
        if (details.primaryDelta != null &&
            details.primaryDelta! > 8 &&
            expanded) {
          onToggle();
        }
      },
      child: AnimatedContainer(
        duration: t.medium,
        curve: t.curve,
        margin: EdgeInsets.symmetric(horizontal: t.spacingMd),
        padding: EdgeInsets.all(expanded ? t.spacingLg : t.spacingSm),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(t.cardRadius),
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x22000000), blurRadius: 18),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(height: t.spacingSm),
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Icon(CupertinoIcons.music_albums)),
                title: Text(state.current?.title ?? ''),
                subtitle: Text(state.current?.artistNames.join(', ') ?? ''),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: state.snapshot.isPlaying ? 'Pause' : 'Play',
                      icon: Icon(
                        state.snapshot.isPlaying
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill,
                      ),
                      onPressed: controller.togglePlay,
                    ),
                    IconButton(
                      tooltip: 'Open player',
                      icon: const Icon(CupertinoIcons.arrow_up_right_circle),
                      onPressed: onOpenFull,
                    ),
                  ],
                ),
                onTap: onToggle,
              ),
            ),
            if (expanded) ...[
              const SizedBox(height: 8),
              Text(
                'Swipe down on this panel or at the top of the list to return.',
                style: AppTextStyles.metadata(context),
              ),
              SizedBox(height: t.spacingSm),
              AppPrimaryButton(
                label: 'Full Now Playing',
                icon: CupertinoIcons.music_note_2,
                onPressed: onOpenFull,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
