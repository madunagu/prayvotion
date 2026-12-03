import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/playback/playback_descriptor.dart';
import 'package:prayvotion/core/playback/quality_resolver.dart';
import 'package:prayvotion/core/playback/unified_media_player.dart';

PlaybackDescriptor _descriptor({
  List<int>? audioBitrates,
  List<int>? videoBitrates,
}) => PlaybackDescriptor(
  mediaId: 'm1',
  duration: const Duration(minutes: 1),
  packageVersion: 1,
  availableModes: {
    if (audioBitrates != null) PlaybackMode.audio,
    if (videoBitrates != null) PlaybackMode.video,
  },
  manifestUrl: 'https://storage.invalid/master.m3u8?expires=600',
  expiresIn: const Duration(seconds: 600),
  audioRenditions: (audioBitrates ?? [])
      .map((b) => RenditionDescriptor(id: 'audio-$b', bitrate: b, codec: 'aac'))
      .toList(),
  videoRenditions: (videoBitrates ?? [])
      .map((b) => RenditionDescriptor(id: 'video-$b', bitrate: b))
      .toList(),
);

void main() {
  const resolver = QualityResolver();

  test('auto delegates to native adaptive selection', () {
    final result = resolver.resolve(
      descriptor: _descriptor(audioBitrates: [64000, 128000]),
      mode: PlaybackMode.audio,
      preset: QualityPreset.auto,
    );
    expect(result, isNull);
  });

  test('high maps to the highest available rendition at or below target', () {
    final result = resolver.resolve(
      descriptor: _descriptor(
        videoBitrates: [800000, 1500000, 3000000, 6000000],
      ),
      mode: PlaybackMode.video,
      preset: QualityPreset.high,
    );
    expect(result?.id, 'video-6000000');
  });

  test('low never selects a bitrate above the target', () {
    final result = resolver.resolve(
      descriptor: _descriptor(audioBitrates: [64000, 96000, 128000]),
      mode: PlaybackMode.audio,
      preset: QualityPreset.low,
    );
    expect(result?.bitrate, lessThanOrEqualTo(96000));
  });

  test('data saver prefers the lowest bitrate audio and avoids video', () {
    final descriptor = _descriptor(
      audioBitrates: [64000, 128000],
      videoBitrates: [800000],
    );
    final result = resolver.resolve(
      descriptor: descriptor,
      mode: PlaybackMode.audio,
      preset: QualityPreset.high,
      dataSaver: true,
    );
    expect(result?.bitrate, 64000);
    expect(
      resolver.availablePresets(
        descriptor: descriptor,
        mode: PlaybackMode.video,
        dataSaver: true,
      ),
      [QualityPreset.minimal],
    );
  });

  test(
    'unavailable rendition returns null instead of advertising a profile',
    () {
      final result = resolver.resolve(
        descriptor: _descriptor(audioBitrates: [64000]),
        mode: PlaybackMode.video,
        preset: QualityPreset.high,
      );
      expect(result, isNull);
    },
  );
}
