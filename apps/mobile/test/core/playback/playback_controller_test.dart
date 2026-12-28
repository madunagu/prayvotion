import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/playback/fake_media_player.dart';
import 'package:prayvotion/core/playback/playback_descriptor.dart';
import 'package:prayvotion/core/playback/playback_repeat_mode.dart';
import 'package:prayvotion/core/playback/playback_controller.dart';
import 'package:prayvotion/core/playback/unified_media_player.dart';

MediaPlaybackItem _item(String id, {bool audio = true, bool video = true}) =>
    MediaPlaybackItem(
      mediaId: id,
      title: 'Title $id',
      artistNames: const ['Artist'],
      artworkUrl: 'https://example.invalid/art.jpg',
      hasAudio: audio,
      hasVideo: video,
    );

void main() {
  late FakeMediaPlayer player;
  late PlaybackController controller;

  setUp(() {
    player = FakeMediaPlayer();
    controller = PlaybackController(player);
  });

  tearDown(() {
    controller.dispose();
    player.dispose();
  });

  test(
    'exactly one session: queue survives state subscriptions and screen-like listeners',
    () async {
      await controller.loadQueue([_item('a'), _item('b')]);
      final firstListener = controller.stateStream.listen((_) {});
      final secondListener = controller.stateStream.listen((_) {});

      expect(controller.state.queue.map((e) => e.mediaId), ['a', 'b']);
      expect(controller.state.currentIndex, 0);

      await firstListener.cancel();
      await secondListener.cancel();
      expect(controller.state.queue.length, 2);
    },
  );

  test(
    'playIndex jumps to a queue entry without recreating the queue',
    () async {
      await controller.loadQueue([_item('a'), _item('b'), _item('c')]);

      await controller.playIndex(2);

      expect(controller.state.queue.map((e) => e.mediaId), ['a', 'b', 'c']);
      expect(controller.state.currentIndex, 2);
      expect(controller.state.snapshot.mediaId, 'c');

      // Out-of-range indices are ignored rather than clearing the session.
      await controller.playIndex(99);
      expect(controller.state.currentIndex, 2);
      expect(controller.state.queue.length, 3);
    },
  );

  test(
    'mode change preserves media id, position, play state, queue and speed',
    () async {
      await controller.loadQueue([_item('a'), _item('b')]);
      await controller.seek(const Duration(seconds: 42));
      await controller.play();
      await controller.setSpeed(1.5);
      final before = controller.state;

      await controller.setMode(PlaybackMode.video);

      final after = controller.state;
      expect(after.snapshot.mediaId, before.snapshot.mediaId);
      expect(after.snapshot.position, const Duration(seconds: 42));
      expect(after.snapshot.isPlaying, isTrue);
      expect(after.queue.length, 2);
      expect(after.speed, 1.5);
      expect(after.mode, PlaybackMode.video);
    },
  );

  test('quality change preserves timeline and play state', () async {
    await controller.loadQueue([_item('a')]);
    await controller.seek(const Duration(seconds: 17));
    await controller.pause();

    await controller.setQuality(QualityPreset.low);

    expect(controller.state.snapshot.position, const Duration(seconds: 17));
    expect(controller.state.snapshot.isPlaying, isFalse);
    expect(controller.state.quality, QualityPreset.low);
  });

  test(
    'controller restores timeline if a native engine resets it on mode change',
    () async {
      player.resetPositionOnModeChange = true;
      await controller.loadQueue([_item('a')]);
      await controller.seek(const Duration(seconds: 90));
      await controller.play();

      await controller.setMode(PlaybackMode.video);

      expect(controller.state.snapshot.position, const Duration(seconds: 90));
      expect(controller.state.snapshot.isPlaying, isTrue);
      expect(controller.state.snapshot.mediaId, 'a');
    },
  );

  test(
    'video requested for audio-only item falls back to audio without stopping',
    () async {
      await controller.loadQueue([_item('a', video: false)]);
      await controller.seek(const Duration(seconds: 12));

      await controller.setMode(PlaybackMode.video);

      expect(controller.state.mode, PlaybackMode.audio);
      expect(controller.state.snapshot.position, const Duration(seconds: 12));
      expect(controller.state.snapshot.isPlaying, isFalse);
    },
  );

  test('next and previous keep media id and position coherent', () async {
    await controller.loadQueue([_item('a'), _item('b')]);
    await controller.next();
    expect(controller.state.current?.mediaId, 'b');
    await controller.seek(const Duration(seconds: 5));
    await controller.previous();
    expect(
      controller.state.snapshot.position,
      Duration.zero,
      reason: 'previous restarts current track when past the 3s threshold',
    );
    await controller.previous();
    expect(controller.state.current?.mediaId, 'a');
  });

  test('toggle play reflects engine state', () async {
    await controller.loadQueue([_item('a')]);
    await controller.togglePlay();
    expect(controller.state.snapshot.isPlaying, isTrue);
    await controller.togglePlay();
    expect(controller.state.snapshot.isPlaying, isFalse);
  });

  test(
    'repeat one restarts the same track at the saved position zero',
    () async {
      await controller.loadQueue([_item('a')]);
      await controller.seek(const Duration(seconds: 42));
      controller.setPlaybackRepeatMode(PlaybackRepeatMode.one);

      await controller.handleTrackEnd();

      expect(controller.state.snapshot.position, Duration.zero);
      expect(controller.state.current?.mediaId, 'a');
    },
  );

  test('repeat all wraps to the first track', () async {
    await controller.loadQueue([_item('a'), _item('b')]);
    controller.setPlaybackRepeatMode(PlaybackRepeatMode.all);
    await controller.next();
    expect(controller.state.current?.mediaId, 'b');
    await controller.next();
    expect(controller.state.current?.mediaId, 'a');
  });

  test('shuffle visits a different track and preserves the queue', () async {
    await controller.loadQueue([_item('a'), _item('b'), _item('c')]);
    controller.toggleShuffle();
    await controller.next();
    expect(controller.state.queue.length, 3);
    expect(controller.state.current?.mediaId, isNot('a'));
  });

  test('data saver locks playback to audio and minimal quality', () async {
    await controller.loadQueue([_item('a')]);
    await controller.applyDescriptor(
      PlaybackDescriptor(
        mediaId: 'a',
        duration: const Duration(minutes: 4),
        packageVersion: 1,
        availableModes: {PlaybackMode.audio, PlaybackMode.video},
        manifestUrl: 'https://storage.invalid/m.m3u8',
        expiresIn: const Duration(seconds: 600),
        audioRenditions: [
          const RenditionDescriptor(id: 'audio-64', bitrate: 64000),
        ],
      ),
    );
    await controller.setDataSaver(true);

    expect(controller.state.dataSaver, isTrue);
    expect(controller.state.mode, PlaybackMode.audio);
    expect(controller.state.quality, QualityPreset.minimal);
    await controller.setMode(PlaybackMode.video);
    expect(controller.state.mode, PlaybackMode.audio);
  });

  test('timestamp deep link seeks without resetting the queue', () async {
    await controller.loadQueue([_item('a'), _item('b')]);
    await controller.applyDescriptor(
      const PlaybackDescriptor(
        mediaId: 'a',
        duration: Duration(minutes: 4),
        packageVersion: 1,
        availableModes: {PlaybackMode.audio},
        manifestUrl: 'https://storage.invalid/m.m3u8',
        expiresIn: Duration(seconds: 600),
      ),
      initialPosition: const Duration(seconds: 125),
    );

    expect(controller.state.snapshot.position, const Duration(seconds: 125));
    expect(controller.state.queue.length, 2);
  });
}
