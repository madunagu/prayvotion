import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/playback/playback_controller.dart';
import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/playback_state.dart';
import '../../../../core/playback/repeat_mode.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/api/api_providers.dart';
import '../../domain/transcript_window.dart';

/// Separate immersive route, not a sixth bottom-navigation destination.
/// Lyrics-first: the active line is animated, manual scrolling suspends
/// auto-follow, and machine transcript is labelled distinctly from lyrics.
class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen> {
  final ScrollController _lyricsController = ScrollController();
  bool _manualScroll = false;

  TranscriptWindow _transcript = const TranscriptWindow(
    available: false,
    machineGenerated: false,
    segments: [],
  );
  String? _loadedMediaId;

  @override
  void initState() {
    super.initState();
    _lyricsController.addListener(() {
      // User-driven scroll suspends auto-follow; programmatic jumps set the flag off.
      if (_lyricsController.position.isScrollingNotifier.value) {
        if (mounted && !_manualScroll) setState(() => _manualScroll = true);
      }
    });
  }

  @override
  void dispose() {
    _lyricsController.dispose();
    super.dispose();
  }

  void _followCurrent(int activeIndex, bool reduced) {
    if (_manualScroll || activeIndex < 0) return;
    final t = tokens(context);
    _lyricsController.animateTo(
      activeIndex * 72.0,
      duration: reduced ? Duration.zero : t.medium,
      curve: t.curve,
    );
  }

  void _loadTranscript(String? mediaId) {
    if (mediaId == null || mediaId == _loadedMediaId) return;
    _loadedMediaId = mediaId;
    ref
        .read(apiClientProvider)
        .transcriptWindow(mediaId, fromMs: 0, toMs: 480000)
        .then((data) {
          if (!mounted) return;
          setState(() => _transcript = TranscriptWindow.fromJson(data));
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(playbackStateProvider).value;
    final controller = ref.read(playbackControllerProvider);
    final item = state?.current;
    final t = tokens(context);
    final reduced = MediaQuery.of(context).disableAnimations;

    final positionMs = state?.snapshot.position.inMilliseconds ?? 0;
    _loadTranscript(state?.current?.mediaId);
    final lyrics = _transcript.lyrics;
    final activeIndex = lyrics.activeIndexAt(positionMs);

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _followCurrent(activeIndex, reduced),
    );

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CupertinoNavigationBar(
              middle: const Text('Now Playing'),
              leading: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => Navigator.of(context).pop(),
                child: const Icon(CupertinoIcons.chevron_down),
              ),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _showQualitySheet(context, controller, state),
                child: const Icon(CupertinoIcons.slider_horizontal_3),
              ),
            ),
            // Compact header + atmospheric artwork identity.
            Padding(
              padding: EdgeInsets.all(t.spacingMd),
              child: Row(
                children: [
                  Hero(
                    tag: 'artwork-${item?.mediaId}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 56,
                        height: 56,
                        color: Theme.of(context).colorScheme.primaryContainer,
                        child: const Icon(CupertinoIcons.music_albums),
                      ),
                    ),
                  ),
                  SizedBox(width: t.spacingSm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item?.title ?? 'Nothing playing',
                          style: AppTextStyles.title(context),
                        ),
                        Text(
                          item?.artistNames.join(', ') ?? '',
                          style: AppTextStyles.metadata(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_manualScroll)
              Align(
                alignment: Alignment.centerRight,
                child: CupertinoButton(
                  onPressed: () {
                    setState(() => _manualScroll = false);
                    _followCurrent(activeIndex, reduced);
                  },
                  child: const Text('Back to current lyric'),
                ),
              ),
            // Lyrics occupy the main area.
            Expanded(
              child: ListView.builder(
                controller: _lyricsController,
                itemCount: lyrics.segments.length,
                itemBuilder: (context, index) {
                  final segment = lyrics.segments[index];
                  return _LyricLine(
                    text: segment.text,
                    source: segment.source,
                    active: index == activeIndex,
                    onTap: () => controller.seek(lyrics.startOf(index)),
                  );
                },
              ),
            ),
            _progressSlider(
              duration: state?.snapshot.duration ?? Duration.zero,
              position: state?.snapshot.position ?? Duration.zero,
              onSeek: (position) => controller.seek(position),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  CupertinoButton(
                    onPressed: () => controller.setMode(
                      state?.mode == PlaybackMode.video
                          ? PlaybackMode.audio
                          : PlaybackMode.video,
                    ),
                    child: Icon(
                      state?.mode == PlaybackMode.video
                          ? CupertinoIcons.video_camera
                          : CupertinoIcons.music_note,
                    ),
                  ),
                  CupertinoButton(
                    onPressed: () => controller.previous(),
                    child: const Icon(CupertinoIcons.backward_fill),
                  ),
                  AnimatedScale(
                    scale: state?.snapshot.isPlaying == true ? 1.1 : 1.0,
                    duration: reduced ? Duration.zero : t.fast,
                    curve: t.curve,
                    child: CupertinoButton(
                      onPressed: controller.togglePlay,
                      child: Icon(
                        state?.snapshot.isPlaying == true
                            ? CupertinoIcons.pause_circle_fill
                            : CupertinoIcons.play_circle_fill,
                        size: 44,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    onPressed: () => controller.next(),
                    child: const Icon(CupertinoIcons.forward_fill),
                  ),
                  CupertinoButton(
                    onPressed: () => controller.setRepeatMode(
                      state?.repeatMode == RepeatMode.off
                          ? RepeatMode.all
                          : state?.repeatMode == RepeatMode.all
                          ? RepeatMode.one
                          : RepeatMode.off,
                    ),
                    child: const Icon(CupertinoIcons.repeat),
                  ),
                ],
              ),
            ),
            SizedBox(height: t.spacingMd),
          ],
        ),
      ),
    );
  }

  void _showQualitySheet(
    BuildContext context,
    PlaybackController controller,
    PlaybackState? state,
  ) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Quality'),
        message: const Text(
          'Maps only to renditions available in the package.',
        ),
        actions: QualityPreset.values
            .map(
              (preset) => CupertinoActionSheetAction(
                onPressed: () {
                  controller.setQuality(preset);
                  Navigator.pop(context);
                },
                child: Text(preset.name),
              ),
            )
            .toList(),
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Widget _progressSlider({
    required Duration duration,
    required Duration position,
    required ValueChanged<Duration> onSeek,
  }) {
    final maxMs = duration.inMilliseconds.toDouble();
    final valueMs = position.inMilliseconds.toDouble();
    final upper = maxMs > valueMs && maxMs.isFinite
        ? maxMs
        : (valueMs > 0 ? valueMs : 1.0);
    final value = valueMs.clamp(0.0, upper);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CupertinoSlider(
        min: 0,
        max: upper,
        value: value,
        onChanged: (v) => onSeek(Duration(milliseconds: v.toInt())),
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
    final t = tokens(context);
    final reduced = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      label: '$text ($source lyric line)',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : t.medium,
          curve: t.curve,
          height: 72,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
          transform: active
              ? Matrix4.diagonal3Values(1.04, 1.04, 1)
              : Matrix4.identity(),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: AppTextStyles.lyric(context, active: active),
          ),
        ),
      ),
    );
  }
}
