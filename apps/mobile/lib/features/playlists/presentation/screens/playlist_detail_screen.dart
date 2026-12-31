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

/// Playlist tracks with a curved header overlapping the hero banner and a
/// bottom now-playing bubble. Swiping up on the bubble (or overscrolling at
/// the bottom of the list) opens `/now-playing`.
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
  bool _openingNowPlaying = false;

  static const _bgColor = Color(0xFF21122E);
  static const _headerColor = Color(0xFF2B1F3A);
  static const _bubbleColor = Color(0xFF2D213B);
  static const _accentPink = Color(0xFFCA71A2);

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
      .whereType()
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

  Future<void> _openNowPlaying() async {
    if (_openingNowPlaying || !mounted) return;
    _openingNowPlaying = true;
    await context.push('/now-playing');
    if (mounted) _openingNowPlaying = false;
  }

  void _onOverscroll(OverscrollNotification notification) {
    if (notification.overscroll > 24 &&
        notification.metrics.pixels >= notification.metrics.maxScrollExtent) {
      _openNowPlaying();
    }
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return '--:--';
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _itemDurationText(dynamic rawItem) {
    if (rawItem is! Map) return '';
    final seconds = rawItem['duration_seconds'] ?? rawItem['duration'];
    if (seconds is num) {
      return _formatDuration(Duration(seconds: seconds.toInt()));
    }
    if (seconds is String && seconds.contains(':')) {
      return seconds;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final playbackState = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);

    if (_status == 'loading') {
      return const Scaffold(
        backgroundColor: _bgColor,
        body: Center(
          child: CircularProgressIndicator.adaptive(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      );
    }
    if (_status == 'error' || _playlist == null) {
      return const Scaffold(
        backgroundColor: _bgColor,
        body: Center(
          child: Text(
            'Could not load playlist.',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final rawItems = (_playlist!['items'] as List?) ?? const [];
    final queue = _buildQueue(rawItems);
    final current = playbackState?.current;
    final currentId = current?.mediaId;
    final isPlaying = playbackState?.snapshot.isPlaying ?? false;
    final heroUrl = (_playlist!['artwork_url'] ??
            _playlist!['cover_url'] ??
            (queue.isNotEmpty ? queue.first.artworkUrl : null))
        ?.toString();

    return Scaffold(
      backgroundColor: _bgColor,
      body: Stack(
        children: [
          NotificationListener<OverscrollNotification>(
            onNotification: (notification) {
              _onOverscroll(notification);
              return false;
            },
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 360 + MediaQuery.paddingOf(context).top,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Rounded hero banner sitting beneath the curved header
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 120 + MediaQuery.paddingOf(context).top,
                          bottom: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(28),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (heroUrl != null && heroUrl.isNotEmpty)
                                  Image.network(
                                    heroUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const ColoredBox(
                                      color: Color(0xFF3E2C4D),
                                    ),
                                  )
                                else
                                  const ColoredBox(color: Color(0xFF3E2C4D)),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0x22000000),
                                        Color(0x88000000),
                                      ],
                                    ),
                                  ),
                                ),
                                // Centered transport controls
                                Align(
                                  alignment: const Alignment(0, 0.45),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      IconButton(
                                        iconSize: 32,
                                        color: Colors.white,
                                        icon: const Icon(
                                          Icons.skip_previous_rounded,
                                        ),
                                        onPressed: queue.isEmpty
                                            ? null
                                            : () {
                                                final idx = queue.indexWhere(
                                                  (e) => e.mediaId == currentId,
                                                );
                                                final prev = idx > 0
                                                    ? idx - 1
                                                    : queue.length - 1;
                                                _playAt(prev, queue);
                                              },
                                      ),
                                      GestureDetector(
                                        onTap: () {
                                          if (current != null) {
                                            controller.togglePlay();
                                          } else if (queue.isNotEmpty) {
                                            _playAt(0, queue);
                                          }
                                        },
                                        child: Container(
                                          width: 68,
                                          height: 68,
                                          decoration: const BoxDecoration(
                                            color: _accentPink,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            isPlaying
                                                ? Icons.pause_rounded
                                                : Icons.play_arrow_rounded,
                                            color: Colors.white,
                                            size: 36,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        iconSize: 32,
                                        color: Colors.white,
                                        icon: const Icon(
                                          Icons.skip_next_rounded,
                                        ),
                                        onPressed: queue.isEmpty
                                            ? null
                                            : () {
                                                final idx = queue.indexWhere(
                                                  (e) => e.mediaId == currentId,
                                                );
                                                final next = idx >= 0
                                                    ? (idx + 1) % queue.length
                                                    : 0;
                                                _playAt(next, queue);
                                              },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Curved dark header overlapping the top of the hero banner
                        Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          height: 184 + MediaQuery.paddingOf(context).top,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: _headerColor,
                              borderRadius: BorderRadius.only(
                                bottomRight: Radius.circular(64),
                              ),
                            ),
                            padding: EdgeInsets.fromLTRB(
                              12,
                              MediaQuery.paddingOf(context).top + 6,
                              12,
                              24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                        color: Colors.white,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(context).maybePop(),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.ios_share_rounded,
                                        color: Colors.white,
                                      ),
                                      onPressed: () {
                                        // Hook up share sheet here
                                      },
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (_playlist!['title'] ?? 'Playlist')
                                            .toString(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          height: 1.15,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${queue.length} Songs',
                                        style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 14,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverList.builder(
                    itemCount: queue.length,
                    itemBuilder: (context, index) {
                      final item = queue[index];
                      final active = item.mediaId == currentId;
                      final durationText = index < rawItems.length
                          ? _itemDurationText(rawItems[index])
                          : '';
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _playAt(index, queue),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          decoration: active
                              ? BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(16),
                                )
                              : null,
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: const Color(0xFF3E2C4D),
                                backgroundImage: item.artworkUrl != null &&
                                        item.artworkUrl!.isNotEmpty
                                    ? NetworkImage(item.artworkUrl!)
                                    : null,
                                child: item.artworkUrl == null ||
                                        item.artworkUrl!.isEmpty
                                    ? const Icon(
                                        CupertinoIcons.music_note,
                                        color: Colors.white70,
                                        size: 18,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: active
                                            ? _accentPink
                                            : Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.artistNames.join(', '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (durationText.isNotEmpty) ...[
                                const SizedBox(width: 12),
                                Text(
                                  durationText,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 13,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Spacer so the bottom bubble never covers the last track
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 150 + MediaQuery.paddingOf(context).bottom + t.spacingMd,
                  ),
                ),
              ],
            ),
          ),
          if (current != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _NowPlayingBubble(
                state: playbackState!,
                bubbleColor: _bubbleColor,
                accentColor: _accentPink,
                onOpenFull: _openNowPlaying,
                onTogglePlay: controller.togglePlay,
              ),
            ),
        ],
      ),
    );
  }
}

class _NowPlayingBubble extends StatelessWidget {
  const _NowPlayingBubble({
    required this.state,
    required this.bubbleColor,
    required this.accentColor,
    required this.onOpenFull,
    required this.onTogglePlay,
  });

  final PlaybackState state;
  final Color bubbleColor;
  final Color accentColor;
  final VoidCallback onOpenFull;
  final VoidCallback onTogglePlay;

  @override
  Widget build(BuildContext context) {
    final position = state.snapshot.position;
    final duration = state.snapshot.duration;
    final progress = (duration.inMilliseconds > 0)
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpenFull,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -180) {
          onOpenFull();
        }
      },
      onVerticalDragUpdate: (details) {
        if ((details.primaryDelta ?? 0) < -12) {
          onOpenFull();
        }
      },
      child: Container(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          MediaQuery.paddingOf(context).bottom + 18,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(44),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44000000),
              blurRadius: 20,
              offset: Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Pink progress bar with white thumb
            LayoutBuilder(
              builder: (context, constraints) {
                final barWidth = constraints.maxWidth;
                final thumbLeft = (barWidth - 16) * progress;
                return SizedBox(
                  height: 20,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Container(
                        height: 6,
                        width: barWidth,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Container(
                        height: 6,
                        width: barWidth * progress,
                        decoration: BoxDecoration(
                          color: accentColor,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Positioned(
                        left: thumbLeft,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.current?.title ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.current?.artistNames.join(', ') ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    state.snapshot.isPlaying
                        ? CupertinoIcons.pause_fill
                        : CupertinoIcons.play_fill,
                    color: Colors.white,
                  ),
                  onPressed: onTogglePlay,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}