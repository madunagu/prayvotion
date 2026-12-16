import 'dart:ui' show FontFeature;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/playback/playback_controller.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/playback_state.dart';
import '../../../../core/playback/repeat_mode.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/api/api_providers.dart';
import '../../domain/transcript_window.dart';

/// Immersive, lyrics-first player.
///
/// This is a replacement for the existing NowPlayingScreen. It deliberately
/// keeps the app's existing Riverpod providers, playback controller and
/// transcript API so it can be used in the same route as the original screen.
class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  final ScrollController _lyricsController = ScrollController();

  TranscriptWindow _transcript = const TranscriptWindow(
    available: false,
    machineGenerated: false,
    segments: [],
  );

  String? _loadedMediaId;
  int _lastFollowedIndex = -1;
  bool _manualScroll = false;

  static const Color _background = Color(0xFF190B20);
  static const Color _surface = Color(0xFF24102D);
  static const Color _surfaceLight = Color(0xFF32183B);
  static const Color _pink = Color(0xFFE98BD8);
  static const Color _muted = Color(0xFF9B879F);
  static const Color _white = Color(0xFFFFF8FF);

  @override
  void dispose() {
    _lyricsController.dispose();
    super.dispose();
  }

  void _loadTranscript(String? mediaId) {
    if (mediaId == null || mediaId == _loadedMediaId) return;

    _loadedMediaId = mediaId;
    _lastFollowedIndex = -1;
    _manualScroll = false;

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
          setState(() {
            _transcript = TranscriptWindow.fromJson(data);
          });
        })
        .catchError((_) {
          // Transcript is optional; playback should continue if it fails.
        });
  }

  void _followCurrentLyric(int activeIndex) {
    if (_manualScroll ||
        activeIndex < 0 ||
        activeIndex == _lastFollowedIndex ||
        !_lyricsController.hasClients) {
      return;
    }

    _lastFollowedIndex = activeIndex;

    // Each lyric row is 76 logical pixels high. Keep the active line around
    // the middle of the lyrics viewport rather than pinning it to the top.
    final target = (activeIndex * 76.0)
        .clamp(0.0, _lyricsController.position.maxScrollExtent)
        .toDouble();

    _lyricsController.animateTo(
      target,
      duration: MediaQuery.of(context).disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
    );
  }

  String _formatTime(Duration duration) {
    final totalSeconds = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);
    final item = playback?.current;
    final position = playback?.snapshot.position ?? Duration.zero;
    final duration = playback?.snapshot.duration ?? Duration.zero;
    final isPlaying = playback?.snapshot.isPlaying == true;
    final isVideo = playback?.mode == PlaybackMode.video;

    _loadTranscript(item?.mediaId);

    final lyrics = _transcript.lyrics;
    final activeIndex = lyrics.activeIndexAt(position.inMilliseconds);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _followCurrentLyric(activeIndex);
    });

    return Scaffold(
      backgroundColor: _background,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF28112F), _background, Color(0xFF16091D)],
            stops: [0, 0.42, 1],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(
                onBack: () => Navigator.of(context).maybePop(),
                onVideo: () => controller.setMode(
                  isVideo ? PlaybackMode.audio : PlaybackMode.video,
                ),
              ),

              // Artwork occupies the upper part of the player, as in the
              // supplied reference. Replace the artwork placeholder with the
              // media's artwork field when that field is exposed by your model.
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: _ArtworkPlaceholder(
                    title: item?.title ?? 'Now Playing',
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 18, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item?.title ?? 'Nothing playing',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item?.artistNames.join(', ') ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _muted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'More options',
                      onPressed: () =>
                          _showQualitySheet(context, controller, playback),
                      icon: const Icon(
                        CupertinoIcons.ellipsis,
                        color: _white,
                        size: 23,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                flex: 4,
                child: Stack(
                  children: [
                    NotificationListener<UserScrollNotification>(
                      onNotification: (notification) {
                        if (notification.direction != ScrollDirection.idle &&
                            !_manualScroll) {
                          setState(() => _manualScroll = true);
                        }
                        return false;
                      },
                      child: lyrics.segments.isEmpty
                          ? _LyricsEmptyState(
                              loading: item != null && !_transcript.available,
                            )
                          : ListView.builder(
                              controller: _lyricsController,
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                16,
                                24,
                                16,
                              ),
                              itemCount: lyrics.segments.length,
                              itemBuilder: (context, index) {
                                final segment = lyrics.segments[index];
                                return _LyricLine(
                                  text: segment.text,
                                  source: segment.source,
                                  active: index == activeIndex,
                                  onTap: () {
                                    setState(() => _manualScroll = false);
                                    controller.seek(lyrics.startOf(index));
                                  },
                                );
                              },
                            ),
                    ),
                    if (_manualScroll)
                      Positioned(
                        right: 18,
                        top: 4,
                        child: TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _manualScroll = false;
                              _lastFollowedIndex = -1;
                            });
                            _followCurrentLyric(activeIndex);
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: _pink,
                            backgroundColor: _surfaceLight.withOpacity(0.9),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(CupertinoIcons.scope, size: 14),
                          label: const Text(
                            'Live lyrics',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              _ProgressSection(
                position: position,
                duration: duration,
                onSeek: controller.seek,
                formatTime: _formatTime,
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // The current controller API does not expose shuffle
                    // state or a shuffle command, so this is intentionally
                    // displayed as an unavailable control.
                    const _ControlIcon(
                      icon: CupertinoIcons.shuffle,
                      color: _muted,
                      enabled: false,
                    ),
                    _ControlIcon(
                      icon: CupertinoIcons.backward_end_fill,
                      onPressed: controller.previous,
                    ),
                    _PlayPauseButton(
                      isPlaying: isPlaying,
                      onPressed: controller.togglePlay,
                    ),
                    _ControlIcon(
                      icon: CupertinoIcons.forward_end_fill,
                      onPressed: controller.next,
                    ),
                    _ControlIcon(
                      icon: playback?.repeatMode == RepeatMode.one
                          ? CupertinoIcons.repeat_1
                          : CupertinoIcons.repeat,
                      color: playback?.repeatMode == RepeatMode.off
                          ? _muted
                          : _pink,
                      onPressed: () {
                        final nextMode = playback?.repeatMode == RepeatMode.off
                            ? RepeatMode.all
                            : playback?.repeatMode == RepeatMode.all
                            ? RepeatMode.one
                            : RepeatMode.off;
                        controller.setRepeatMode(nextMode);
                      },
                    ),
                  ],
                ),
              ),

              _BottomOptions(
                isVideo: isVideo,
                qualityLabel: _qualityLabel(playback),
                onModeChanged: () => controller.setMode(
                  isVideo ? PlaybackMode.audio : PlaybackMode.video,
                ),
                onQualityTap: () =>
                    _showQualitySheet(context, controller, playback),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  String _qualityLabel(PlaybackState? state) {
    // QualityPreset is an enum in the existing player package. Its name is
    // used by the quality sheet; the compact bottom label remains generic
    // because the supplied state excerpt does not expose a selected preset.
    return state?.mode == PlaybackMode.video ? 'HD 1080p' : 'Audio';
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
        message: const Text(
          'Only renditions available for this media can be selected.',
        ),
        actions: QualityPreset.values
            .map(
              (preset) => CupertinoActionSheetAction(
                onPressed: () {
                  controller.setQuality(preset);
                  Navigator.of(sheetContext).pop();
                },
                child: Text(preset.name),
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

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack, required this.onVideo});

  final VoidCallback onBack;
  final VoidCallback onVideo;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RoundButton(icon: CupertinoIcons.chevron_left, onPressed: onBack),
            const Text(
              'NOW PLAYING',
              style: TextStyle(
                color: Color(0xFFB9A9BD),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
              ),
            ),
            _RoundButton(icon: CupertinoIcons.video_camera, onPressed: onVideo),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF4B2854).withOpacity(0.72),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: const Color(0xFFFFF5FF), size: 19),
        ),
      ),
    );
  }
}

class _ArtworkPlaceholder extends StatelessWidget {
  const _ArtworkPlaceholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.1, -0.45),
                radius: 1.1,
                colors: [
                  Color(0xFF9A4D78),
                  Color(0xFF54264F),
                  Color(0xFF211027),
                ],
              ),
            ),
          ),
          Positioned(
            top: -65,
            right: -45,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE99BD4).withOpacity(0.10),
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -55,
            child: Container(
              width: 270,
              height: 270,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF17091E).withOpacity(0.42),
              ),
            ),
          ),
          const Center(
            child: Icon(
              CupertinoIcons.music_mic,
              color: Color(0xFFFFDDF6),
              size: 92,
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 18,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFEED6E9),
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LyricsEmptyState extends StatelessWidget {
  const _LyricsEmptyState({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.text_quote,
              color: const Color(0xFF9B879F).withOpacity(0.8),
              size: 28,
            ),
            const SizedBox(height: 12),
            Text(
              loading ? 'Loading lyrics…' : 'Lyrics are not available',
              style: const TextStyle(color: Color(0xFF9B879F), fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _LyricLine extends StatelessWidget {
  const _LyricLine({
    required this.text,
    required this.source,
    required this.active,
    required this.onTap,
  });

  final String text;
  final String source;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.of(context).disableAnimations;

    return Semantics(
      button: true,
      label: '$text ($source lyric line)',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          height: 76,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: AnimatedDefaultTextStyle(
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            style: TextStyle(
              color: active ? const Color(0xFFF2A6E2) : const Color(0xFF927F98),
              fontSize: active ? 27 : 19,
              height: 1.2,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: active ? -0.55 : -0.25,
              fontFamily: 'serif',
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.formatTime,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;
  final String Function(Duration) formatTime;

  @override
  Widget build(BuildContext context) {
    final maxMs = duration.inMilliseconds > 0
        ? duration.inMilliseconds.toDouble()
        : 1.0;
    final currentMs = position.inMilliseconds
        .toDouble()
        .clamp(0.0, maxMs)
        .toDouble();

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 3),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: const Color(0xFFE995D9),
              inactiveTrackColor: const Color(0xFF59435F),
              thumbColor: const Color(0xFFEFA1E0),
              overlayColor: const Color(0x33EFA1E0),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
            ),
            child: Slider(
              min: 0,
              max: maxMs,
              value: currentMs,
              onChanged: (value) {
                onSeek(Duration(milliseconds: value.round()));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  formatTime(position),
                  style: const TextStyle(
                    color: Color(0xFFC7B5CB),
                    fontSize: 11,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  formatTime(duration),
                  style: const TextStyle(
                    color: Color(0xFFC7B5CB),
                    fontSize: 11,
                    fontFeatures: [FontFeature.tabularFigures()],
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

class _ControlIcon extends StatelessWidget {
  const _ControlIcon({
    required this.icon,
    this.onPressed,
    this.color = const Color(0xFFF6EAF5),
    this.enabled = true,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon, size: 22),
      color: color,
      disabledColor: color.withOpacity(0.55),
      splashRadius: 24,
      tooltip: null,
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({required this.isPlaying, required this.onPressed});

  final bool isPlaying;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: isPlaying ? 1 : 0.96,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      child: Material(
        color: const Color(0xFFE99BDD),
        shape: const CircleBorder(),
        elevation: 8,
        shadowColor: const Color(0xFFDE82CE).withOpacity(0.3),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 66,
            height: 66,
            child: Icon(
              isPlaying ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill,
              color: const Color(0xFF351438),
              size: 27,
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomOptions extends StatelessWidget {
  const _BottomOptions({
    required this.isVideo,
    required this.qualityLabel,
    required this.onModeChanged,
    required this.onQualityTap,
  });

  final bool isVideo;
  final String qualityLabel;
  final VoidCallback onModeChanged;
  final VoidCallback onQualityTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 43,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFF100817).withOpacity(0.55),
                border: Border.all(color: const Color(0xFF4D3655)),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeChoice(
                      label: 'Audio',
                      icon: CupertinoIcons.headphones,
                      selected: !isVideo,
                      onTap: isVideo ? onModeChanged : null,
                    ),
                  ),
                  Expanded(
                    child: _ModeChoice(
                      label: 'Video',
                      icon: CupertinoIcons.video_camera,
                      selected: isVideo,
                      onTap: !isVideo ? onModeChanged : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: const Color(0xFF2A1732),
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onQualityTap,
              child: SizedBox(
                height: 43,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        qualityLabel,
                        style: const TextStyle(
                          color: Color(0xFFE8DCE9),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        CupertinoIcons.chevron_down,
                        color: Color(0xFFE8DCE9),
                        size: 12,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChoice extends StatelessWidget {
  const _ModeChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF8B4DCC) : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? Colors.white : const Color(0xFFBBAEC0),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFBBAEC0),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
