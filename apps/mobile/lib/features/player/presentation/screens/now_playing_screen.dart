import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/downloads/download_manager.dart';
import '../../../../core/downloads/download_providers.dart';
import '../../../../core/downloads/download_record.dart';
import '../../../../core/playback/playback_controller.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/playback_state.dart';
import '../../../../core/playback/playback_repeat_mode.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../../playlists/presentation/widgets/add_to_playlist_sheet.dart';
import '../../domain/transcript_window.dart';

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  final ScrollController _lyricsController = ScrollController();
  final TextEditingController _commentController = TextEditingController();
  late final AnimationController _collapseController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  TranscriptWindow _transcript = const TranscriptWindow(
    available: false,
    machineGenerated: false,
    segments: [],
  );

  String? _loadedMediaId;
  int _lastFollowedIndex = -1;
  bool _manualScroll = false;
  bool _sheetShown = false;
  String _panel = 'lyrics'; // lyrics | comments | queue
  bool _liked = false;
  int _likeCount = 0;
  bool _downloadBusy = false;
  bool _submittingComment = false;
  int _commentsRefreshTick = 0;
  bool _isLoggedIn = false;

  static const Color _bg = Color(0xFF190822);
  static const Color _sheetBg = Color(0xFF210A2B);
  static const Color _pillBg = Color(0xFF331740);
  static const Color _textPrimary = Color(0xFFFFF8FF);
  static const Color _textMuted = Color(0xFF9C7AA6);

  @override
  void dispose() {
    _collapseController.dispose();
    _lyricsController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadEngagement(String mediaId) async {
    try {
      final detail = await ref.read(apiClientProvider).media(mediaId);
      if (!mounted) return;
      setState(() {
        _liked = detail['liked_by_me'] == true;
        _likeCount = (detail['like_count'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // Decorative engagement; do not interrupt playback.
    }
  }

  Future<void> _toggleLike(String mediaId) async {
    final wasLiked = _liked;
    final previousCount = _likeCount;
    setState(() {
      _liked = !_liked;
      _likeCount += _liked ? 1 : -1;
    });
    try {
      final data = await ref
          .read(apiClientProvider)
          .toggleContentLike('media', mediaId);
      if (!mounted) return;
      setState(() {
        _liked = data['liked_by_me'] == true;
        _likeCount = (data['like_count'] as num?)?.toInt() ?? _likeCount;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _liked = wasLiked;
        _likeCount = previousCount;
      });
    }
  }

  Future<void> _download(MediaPlaybackItem item, PlaybackMode mode) async {
    if (_downloadBusy) return;
    setState(() => _downloadBusy = true);
    try {
      final descriptor = await ref
          .read(apiClientProvider)
          .downloadDescriptor(
            item.mediaId,
            mode: mode == PlaybackMode.video ? 'video' : 'audio',
          );
      final url = descriptor['url']?.toString() ?? '';
      if (url.isEmpty) throw const FormatException('No download URL');
      final docs = await getApplicationDocumentsDirectory();
      final downloadDir = Directory('${docs.path}/downloads');
      if (!downloadDir.existsSync()) {
        downloadDir.createSync(recursive: true);
      }
      final safeId = item.mediaId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final ok = await ref
          .read(downloadManagerProvider)
          .start(
            DownloadRequest(
              mediaId: item.mediaId,
              mode: mode == PlaybackMode.video
                  ? DownloadMode.video
                  : DownloadMode.audio,
              rendition: descriptor['rendition_id']?.toString() ?? '',
              localAssetId: '${downloadDir.path}/$safeId-${mode.name}.mp4',
              signedUrl: url,
              totalBytes: (descriptor['size_bytes'] as num?)?.toInt() ?? 0,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? 'Download complete. Available in Library > Downloads.'
                  : 'Download failed. Please try again.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Download unavailable: $error')));
      }
    } finally {
      if (mounted) setState(() => _downloadBusy = false);
    }
  }

  Future<void> _submitComment(String mediaId) async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _submittingComment) return;
    setState(() => _submittingComment = true);
    try {
      await ref.read(apiClientProvider).addComment('media', mediaId, text);
      // .addComment(type: 'media', id: mediaId, body: text);
      if (!mounted) return;
      _commentController.clear();
      setState(() => _commentsRefreshTick++);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not post comment.')),
        );
      }
    } finally {
      if (mounted) setState(() => _submittingComment = false);
    }
  }

  void _loadTranscript(String? mediaId) {
    if (mediaId == null || mediaId == _loadedMediaId) return;

    _loadedMediaId = mediaId;
    _lastFollowedIndex = -1;
    _manualScroll = false;
    _liked = false;
    _likeCount = 0;
    _loadEngagement(mediaId);
    _checkLogin();

    _transcript = const TranscriptWindow(
      available: false,
      machineGenerated: false,
      segments: [],
    );

    ref
        .read(apiClientProvider)
        .transcriptWindow(mediaId, fromMs: 0, toMs: 480000)
        .then((data) {
          if (!mounted || _loadedMediaId != mediaId) return;
          setState(() => _transcript = TranscriptWindow.fromJson(data));
        })
        .catchError((_) {});
  }

  void _followCurrentLyric(int activeIndex) {
    if (_manualScroll ||
        _panel == 'comments' || _panel == 'queue' ||
        activeIndex < 0 ||
        activeIndex == _lastFollowedIndex ||
        !_lyricsController.hasClients) {
      return;
    }

    _lastFollowedIndex = activeIndex;
    final target = (activeIndex * 54.0)
        .clamp(0.0, _lyricsController.position.maxScrollExtent)
        .toDouble();

    _lyricsController.animateTo(
      target,
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 380),
      curve: Curves.easeInOutCubic,
    );
  }

  String _formatTime(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    return '${totalSeconds ~/ 60}:${(totalSeconds % 60).toString().padLeft(2, '0')}';
  }

  /// Pull down collapses Now Playing back to the playing/miniplayer view.
  void _collapseBack(OverscrollNotification notification) {
    if (_sheetShown || notification.overscroll >= 0) return;
    if (notification.metrics.pixels > 0.5) return;
    _sheetShown = true;
    _collapseController.forward().whenComplete(() {
      if (mounted && context.canPop()) context.pop();
    });
  }

  void _checkLogin() async {
    // Wire this to your auth provider if available; fallback checks token/session.
    _isLoggedIn = await ref.read(apiClientProvider).isAuthenticated;
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);
    final item = playback?.current;
    final position = playback?.snapshot.position ?? Duration.zero;
    final duration = playback?.snapshot.duration ?? Duration.zero;
    final isPlaying = playback?.snapshot.isPlaying == true;
    final mode = playback?.mode ?? PlaybackMode.audio;
    final isVideo = mode == PlaybackMode.video;
    final quality = playback?.quality ?? QualityPreset.auto;

    _loadTranscript(item?.mediaId);

    final lyrics = _transcript.lyrics;
    final activeIndex = lyrics.activeIndexAt(position.inMilliseconds);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _followCurrentLyric(activeIndex);
    });

    // final mediaHeight = (MediaQuery.sizeOf(context).height * 0.36).clamp(
    //   220.0,
    //   340.0,
    // );
    // final title = item?.title ?? 'Nothing playing';
    // final artist = item?.artistNames.isEmpty ?? true
    //     ? 'Unknown artist'
    //     : item!.artistNames.join(', ');
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    final barHeight = statusBarHeight + 56.0;
    final mediaHeight = (MediaQuery.sizeOf(context).height * 0.36).clamp(
      230.0,
      340.0,
    );
    final title = item?.title ?? 'Nothing playing';
    final artist = item?.artistNames.isEmpty ?? true
        ? 'Unknown artist'
        : item!.artistNames.join(', ');

    return AnimatedBuilder(
      animation: _collapseController,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_collapseController.value);
        return Transform.translate(
          offset: Offset(0, 90 * t),
          child: Transform.scale(
            scale: 1 - 0.16 * t,
            alignment: Alignment.bottomCenter,
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(top: Radius.circular(32 * t)),
              child: Opacity(
                opacity: 1 - 0.75 * t,
                child: Scaffold(
                  backgroundColor: _bg,
                  body: Column(
                    children: [
                      Expanded(
                        child: NotificationListener<OverscrollNotification>(
                          onNotification: (notification) {
                            _collapseBack(notification);
                            return false;
                          },
                          child: CustomScrollView(
                            controller: _panel == 'lyrics'
                                ? _lyricsController
                                : null,
                            slivers: [
                              SliverAppBar(
                                pinned: true,
                                stretch: true,
                                expandedHeight: mediaHeight,
                                collapsedHeight: barHeight,
                                toolbarHeight: 56,
                                elevation: 0,
                                backgroundColor: _bg,
                                surfaceTintColor: Colors.transparent,
                                leadingWidth: 68,
                                leading: Padding(
                                  padding: const EdgeInsets.only(left: 16),
                                  child: Center(
                                    child: _RoundButton(
                                      icon: CupertinoIcons.chevron_left,
                                      tooltip: 'Back',
                                      onPressed: () => context.pop(),
                                    ),
                                  ),
                                ),
                                actions: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Center(
                                      child: _RoundButton(
                                        icon: CupertinoIcons.music_note_list,
                                        tooltip: 'Playlist',
                                        active: _panel == 'queue',
                                        onPressed: () => setState(() => _panel = _panel == 'queue' ? 'lyrics' : 'queue'),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 16),
                                    child: Center(
                                      child: _RoundButton(
                                        icon: _panel == 'comments'
                                            ? CupertinoIcons.chat_bubble_fill
                                            : CupertinoIcons.chat_bubble,
                                        tooltip: _panel == 'comments' ? 'Show lyrics' : 'Comments',
                                        active: _panel == 'comments',
                                        onPressed: () => setState(() => _panel = _panel == 'comments' ? 'lyrics' : 'comments'),
                                      ),
                                    ),
                                  ),
                                ],
                                flexibleSpace: FlexibleSpaceBar(
                                  collapseMode: CollapseMode.parallax,
                                  background: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      isVideo
                                          ? _VideoSurface(item: item)
                                          : _ArtworkBackdrop(
                                              url: item?.artworkUrl,
                                            ),
                                      const DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Color(0x880D0412),
                                              Color(0x10190822),
                                              Color(0xEE210A2B),
                                            ],
                                            stops: [0.0, 0.55, 1.0],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Rounded sheet header + media details row (slides with scroll)
                              SliverToBoxAdapter(
                                child: Transform.translate(
                                  offset: const Offset(0, -24),
                                  child: Container(
                                    decoration: const BoxDecoration(
                                      color: _sheetBg,
                                      borderRadius: BorderRadius.vertical(
                                        top: Radius.circular(32),
                                      ),
                                    ),
                                    padding: const EdgeInsets.fromLTRB(
                                      20,
                                      20,
                                      12,
                                      12,
                                    ),
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          child: SizedBox(
                                            width: 54,
                                            height: 54,
                                            child:
                                                item?.artworkUrl != null &&
                                                    item!.artworkUrl.isNotEmpty
                                                ? AppNetworkImage(
                                                    url: item.artworkUrl,
                                                    fallbackIcon: CupertinoIcons
                                                        .music_note,
                                                    fit: BoxFit.cover,
                                                  )
                                                : Container(
                                                    color: _pillBg,
                                                    alignment: Alignment.center,
                                                    child: const Icon(
                                                      CupertinoIcons.music_note,
                                                      color: _textPrimary,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _textPrimary,
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                artist,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: _textMuted,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        _MediaOptionsMenu(
                                          liked: _liked,
                                          likeCount: _likeCount,
                                          downloadBusy: _downloadBusy,
                                          enabled: item != null,
                                          onLike: item == null
                                              ? null
                                              : () => _toggleLike(item.mediaId),
                                          onDownload: item == null
                                              ? null
                                              : () => _download(item, mode),
                                          onAddToPlaylist: item == null
                                              ? null
                                              : () => showCupertinoModalPopup(
                                                  context: context,
                                                  builder: (_) =>
                                                      AddToPlaylistSheet(
                                                        mediaId: item.mediaId,
                                                        title: item.title,
                                                      ),
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // Lyrics / Comments / Queue
                              if (_panel == 'comments')
                                SliverFillRemaining(
                                  hasScrollBody: true,
                                  child: _CommentsSliverBody(
                                    mediaId: item?.mediaId,
                                    refreshTick: _commentsRefreshTick,
                                  ),
                                )
                              else if (_panel == 'queue')
                                _QueueSliverBody(controller: controller)
                              else if (lyrics.segments.isEmpty)
                                SliverFillRemaining(
                                  hasScrollBody: false,
                                  child: ColoredBox(
                                    color: _sheetBg,
                                    child: _LyricsEmptyState(
                                      loading:
                                          item != null &&
                                          !_transcript.available,
                                    ),
                                  ),
                                )
                              else
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    0,
                                    24,
                                    24,
                                  ),
                                  sliver: SliverList.builder(
                                    itemCount: lyrics.segments.length,
                                    itemBuilder: (context, index) {
                                      final segment = lyrics.segments[index];
                                      return ColoredBox(
                                        color: _sheetBg,
                                        child: _LyricLine(
                                          text: segment.text,
                                          active: index == activeIndex,
                                          onTap: () {
                                            setState(
                                              () => _manualScroll = false,
                                            );
                                            controller.seek(
                                              lyrics.startOf(index),
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      // Keep the comment composer docked right above controls when open
                      if (_panel == 'comments')
                        _CommentComposerBar(
                          mediaId: item?.mediaId,
                          isLoggedIn: _isLoggedIn,
                          controller: _commentController,
                          submitting: _submittingComment,
                          onSubmit: item == null
                              ? null
                              : () => _submitComment(item.mediaId),
                          onSignIn: () => context.push('/login'),
                        ),

                      // Pinned transport controls + Audio/Video + Quality
                      ColoredBox(
                        color: _sheetBg,
                        child: _PlayerControls(
                          position: position,
                          duration: duration,
                          isPlaying: isPlaying,
                          repeatMode:
                              playback?.repeatMode ?? PlaybackRepeatMode.off,
                          mode: mode,
                          quality: quality,
                          onSeek: controller.seek,
                          onTogglePlay: controller.togglePlay,
                          onNext: controller.next,
                          onPrevious: controller.previous,
                          onRepeat: () {
                            final current =
                                playback?.repeatMode ?? PlaybackRepeatMode.off;
                            final next = current == PlaybackRepeatMode.off
                                ? PlaybackRepeatMode.all
                                : current == PlaybackRepeatMode.all
                                ? PlaybackRepeatMode.one
                                : PlaybackRepeatMode.off;
                            controller.setPlaybackRepeatMode(next);
                          },
                          onModeChanged: controller.setMode,
                          onQuality: () =>
                              _showQualitySheet(context, controller, playback),
                          formatTime: _formatTime,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showQualitySheet(
    BuildContext context,
    PlaybackController controller,
    PlaybackState? state,
  ) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: const Text('Playback quality'),
        actions: QualityPreset.values
            .map(
              (preset) => CupertinoActionSheetAction(
                onPressed: () {
                  controller.setQuality(preset);
                  Navigator.of(sheetContext).pop();
                },
                child: Text(_qualityLabel(preset)),
              ),
            )
            .toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }
}

class _MediaOptionsMenu extends StatelessWidget {
  const _MediaOptionsMenu({
    required this.liked,
    required this.likeCount,
    required this.downloadBusy,
    required this.enabled,
    this.onLike,
    this.onDownload,
    this.onAddToPlaylist,
  });

  final bool liked;
  final int likeCount;
  final bool downloadBusy;
  final bool enabled;
  final VoidCallback? onLike;
  final VoidCallback? onDownload;
  final VoidCallback? onAddToPlaylist;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      enabled: enabled,
      color: const Color(0xFF2E123B),
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      icon: const Icon(Icons.more_vert, color: Color(0xFFFFF8FF)),
      onSelected: (value) {
        switch (value) {
          case 'like':
            onLike?.call();
          case 'download':
            onDownload?.call();
          case 'playlist':
            onAddToPlaylist?.call();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'like',
          child: Row(
            children: [
              Icon(
                liked ? Icons.favorite : CupertinoIcons.heart,
                size: 19,
                color: liked
                    ? const Color(0xFFE84D8A)
                    : const Color(0xFFFFF8FF),
              ),
              const SizedBox(width: 12),
              Text(
                liked ? 'Unlike' : 'Like',
                style: const TextStyle(color: Color(0xFFFFF8FF)),
              ),
              if (likeCount > 0) ...[
                const Spacer(),
                Text(
                  '$likeCount',
                  style: const TextStyle(
                    color: Color(0xFF9C7AA6),
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'download',
          enabled: !downloadBusy,
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.cloud_download,
                size: 19,
                color: Color(0xFFFFF8FF),
              ),
              const SizedBox(width: 12),
              Text(
                downloadBusy ? 'Downloading…' : 'Download',
                style: const TextStyle(color: Color(0xFFFFF8FF)),
              ),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'playlist',
          child: Row(
            children: [
              Icon(
                CupertinoIcons.music_note_list,
                size: 19,
                color: Color(0xFFFFF8FF),
              ),
              SizedBox(width: 12),
              Text(
                'Add to playlist',
                style: TextStyle(color: Color(0xFFFFF8FF)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QueueSliverBody extends ConsumerWidget {
  const _QueueSliverBody({required this.controller});
  final dynamic controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playbackStateProvider).value;
    final queue = state?.queue ?? const <MediaPlaybackItem>[];
    final current = state?.currentIndex ?? -1;
    if (queue.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text('Your queue is empty.', style: TextStyle(color: Color(0xFFD3B3DD))),
        ),
      );
    }
    return SliverReorderableList(
      itemCount: queue.length,
      onReorder: (oldIndex, newIndex) {
        (controller as dynamic).reorderQueue(oldIndex, newIndex);
      },
      itemBuilder: (context, index) {
        final track = queue[index];
        final active = index == current;
        return Material(
          key: ValueKey('q-${track.mediaId}-$index'),
          color: Colors.transparent,
          child: ListTile(
            leading: ReorderableDragStartListener(
              index: index,
              child: Icon(CupertinoIcons.line_horizontal_3, color: active ? const Color(0xFFE98BD8) : const Color(0xFF9B879F)),
            ),
            title: Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? const Color(0xFFE98BD8) : const Color(0xFFFFF8FF),
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            subtitle: Text(
              track.artistNames.join(', '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF9B879F)),
            ),
            trailing: active
                ? const Icon(CupertinoIcons.play_fill, color: Color(0xFFE98BD8), size: 18)
                : null,
            onTap: () => (controller as dynamic).playIndex(index),
          ),
        );
      },
    );
  }
}

class _CommentsSliverBody extends StatelessWidget {
  const _CommentsSliverBody({required this.mediaId, required this.refreshTick});

  final String? mediaId;
  final int refreshTick;

  static const Color _sheetBg = Color(0xFF210A2B);
  static const Color _textMuted = Color(0xFF9C7AA6);

  @override
  Widget build(BuildContext context) {
    if (mediaId == null) {
      return const ColoredBox(
        color: _sheetBg,
        child: Center(
          child: Text(
            'Nothing playing',
            style: TextStyle(color: _textMuted, fontSize: 13),
          ),
        ),
      );
    }

    return ColoredBox(
      color: _sheetBg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: CommentsList(
          key: ValueKey<String>('comments-$mediaId-$refreshTick'),
          type: 'media',
          id: mediaId!,
        ),
      ),
    );
  }
}

class _CommentComposerBar extends StatelessWidget {
  const _CommentComposerBar({
    required this.mediaId,
    required this.isLoggedIn,
    required this.controller,
    required this.submitting,
    required this.onSubmit,
    required this.onSignIn,
  });

  final String? mediaId;
  final bool isLoggedIn;
  final TextEditingController controller;
  final bool submitting;
  final VoidCallback? onSubmit;
  final VoidCallback onSignIn;

  static const Color _barBg = Color(0xFF2A1036);
  static const Color _border = Color(0xFF421E52);
  static const Color _inputBg = Color(0xFF1A0922);
  static const Color _accent = Color(0xFFE38BE0);
  static const Color _textPrimary = Color(0xFFFFF8FF);
  static const Color _textMuted = Color(0xFF9C7AA6);

  @override
  Widget build(BuildContext context) {
    final enabled = mediaId != null && !submitting;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: _barBg,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: isLoggedIn
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(0xFF421E52),
                  child: Icon(Icons.person, size: 16, color: Color(0xFFD3B3DD)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: controller,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: enabled ? (_) => onSubmit?.call() : null,
                    style: const TextStyle(color: _textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: mediaId == null
                          ? 'Play a track to comment…'
                          : 'Add a comment…',
                      hintStyle: const TextStyle(color: _textMuted),
                      filled: true,
                      fillColor: _inputBg,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: enabled ? onSubmit : null,
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _accent,
                          ),
                        )
                      : Text(
                          'Post',
                          style: TextStyle(
                            color: enabled ? _accent : _textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Sign in to post a comment.',
                  style: TextStyle(color: _textMuted, fontSize: 13),
                ),
                TextButton(
                  onPressed: onSignIn,
                  child: const Text(
                    'Sign in',
                    style: TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _PlayerControls extends StatelessWidget {
  const _PlayerControls({
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.repeatMode,
    required this.mode,
    required this.quality,
    required this.onSeek,
    required this.onTogglePlay,
    required this.onNext,
    required this.onPrevious,
    required this.onRepeat,
    required this.onModeChanged,
    required this.onQuality,
    required this.formatTime,
  });

  final Duration position;
  final Duration duration;
  final bool isPlaying;
  final PlaybackRepeatMode repeatMode;
  final PlaybackMode mode;
  final QualityPreset quality;
  final ValueChanged<Duration> onSeek;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onRepeat;
  final ValueChanged<PlaybackMode> onModeChanged;
  final VoidCallback onQuality;
  final String Function(Duration) formatTime;

  @override
  Widget build(BuildContext context) {
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds)
              .clamp(0.0, 1.0)
              .toDouble()
        : 0.0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3.5,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 6.5,
                ),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: const Color(0xFFE38BE0),
                inactiveTrackColor: const Color(0xFF472556),
                thumbColor: const Color(0xFFE38BE0),
              ),
              child: Slider(
                value: progress,
                onChanged: (value) => onSeek(duration * value),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatTime(position),
                    style: const TextStyle(
                      color: Color(0xFF9C7AA6),
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    formatTime(duration),
                    style: const TextStyle(
                      color: Color(0xFF9C7AA6),
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    CupertinoIcons.shuffle,
                    color: Color(0xFFFFF8FF),
                    size: 22,
                  ),
                ),
                IconButton(
                  onPressed: onPrevious,
                  icon: const Icon(
                    CupertinoIcons.backward_end_fill,
                    color: Color(0xFFFFF8FF),
                    size: 24,
                  ),
                ),
                SizedBox(
                  width: 60,
                  height: 60,
                  child: Material(
                    color: const Color(0xFFE38BE0),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onTogglePlay,
                      child: Icon(
                        isPlaying
                            ? CupertinoIcons.pause_fill
                            : CupertinoIcons.play_fill,
                        color: const Color(0xFF210A2B),
                        size: 26,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onNext,
                  icon: const Icon(
                    CupertinoIcons.forward_end_fill,
                    color: Color(0xFFFFF8FF),
                    size: 24,
                  ),
                ),
                IconButton(
                  onPressed: onRepeat,
                  icon: Icon(
                    repeatMode == PlaybackRepeatMode.one
                        ? CupertinoIcons.repeat_1
                        : CupertinoIcons.repeat,
                    color: repeatMode == PlaybackRepeatMode.off
                        ? const Color(0xFFFFF8FF)
                        : const Color(0xFFE38BE0),
                    size: 22,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF331740),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModePill(
                            label: 'Audio',
                            icon: Icons.headphones_rounded,
                            selected: mode == PlaybackMode.audio,
                            onTap: () => onModeChanged(PlaybackMode.audio),
                          ),
                        ),
                        Expanded(
                          child: _ModePill(
                            label: 'Video',
                            icon: CupertinoIcons.video_camera,
                            selected: mode == PlaybackMode.video,
                            onTap: () => onModeChanged(PlaybackMode.video),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: onQuality,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF331740),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _qualityLabel(quality),
                          style: const TextStyle(
                            color: Color(0xFFFFF8FF),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          CupertinoIcons.chevron_down,
                          color: Color(0xFFFFF8FF),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF8446C9) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: const Color(0xFFFFF8FF)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFFFF8FF),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _qualityLabel(QualityPreset preset) => preset.name;

class _ArtworkBackdrop extends StatelessWidget {
  const _ArtworkBackdrop({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url != null && url!.isNotEmpty) {
      return AppNetworkImage(
        url: url!,
        fallbackIcon: CupertinoIcons.music_note,
        fit: BoxFit.cover,
      );
    }
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.1, -0.35),
          radius: 1.1,
          colors: [Color(0xFF9A4D78), Color(0xFF54264F), Color(0xFF211027)],
        ),
      ),
    );
  }
}

class _VideoSurface extends StatelessWidget {
  const _VideoSurface({required this.item});

  final MediaPlaybackItem? item;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF120816),
      image: item?.artworkUrl != null && item!.artworkUrl.isNotEmpty
          ? DecorationImage(
              image: NetworkImage(item!.artworkUrl),
              fit: BoxFit.cover,
              onError: (Object _, StackTrace? stack) {},
            )
          : null,
    ),
    child: const Center(
      child: Icon(
        CupertinoIcons.play_rectangle,
        color: Color(0x66FFFFFF),
        size: 64,
      ),
    ),
  );
}

class _LyricsEmptyState extends StatelessWidget {
  const _LyricsEmptyState({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.text_quote,
            color: const Color(0xFF9C7AA6).withValues(alpha: 0.8),
            size: 34,
          ),
          const SizedBox(height: 12),
          Text(
            loading ? 'Loading lyrics…' : 'No lyrics for this track yet.',
            style: const TextStyle(color: Color(0xFF9C7AA6), fontSize: 13),
          ),
        ],
      ),
    ),
  );
}

class _LyricLine extends StatelessWidget {
  const _LyricLine({
    required this.text,
    required this.active,
    required this.onTap,
  });

  final String text;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: GestureDetector(
      onTap: onTap,
      child: Center(
        child: AnimatedDefaultTextStyle(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 220),
          style: TextStyle(
            color: active ? const Color(0xFFFFF8FF) : const Color(0xFF8F6A9A),
            fontSize: active ? 22 : 16,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            fontFamily: active ? 'Georgia' : null,
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final bool active;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip ?? 'Player action',
    child: Material(
      color: active
          ? const Color(0xFF8446C9).withValues(alpha: 0.9)
          : const Color(0xFF4B2854).withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: const Color(0xFFFFF8FF), size: 20),
        ),
      ),
    ),
  );
}
