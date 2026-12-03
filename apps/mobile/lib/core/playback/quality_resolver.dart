import 'playback_descriptor.dart';
import 'unified_media_player.dart';

/// Maps user-facing presets to renditions that actually exist in the package.
/// Never advertises a profile the server does not contain (plan §11.0.2).
final class QualityResolver {
  const QualityResolver();

  RenditionDescriptor? resolve({
    required PlaybackDescriptor descriptor,
    required PlaybackMode mode,
    required QualityPreset preset,
    bool dataSaver = false,
  }) {
    final renditions = mode == PlaybackMode.video
        ? descriptor.videoRenditions
        : descriptor.audioRenditions;
    if (renditions.isEmpty) return null;

    if (!dataSaver && preset == QualityPreset.auto) {
      return null; // native adaptive
    }

    final sorted = [...renditions]
      ..sort((a, b) => (a.bitrate ?? 0).compareTo(b.bitrate ?? 0));

    if (dataSaver || preset == QualityPreset.minimal) {
      return sorted.first; // lowest bitrate available
    }

    final targetBitrate = switch (preset) {
      QualityPreset.high => 6_000_000,
      QualityPreset.standard => 3_000_000,
      QualityPreset.low => 96_000,
      QualityPreset.auto || QualityPreset.minimal => 0,
    };

    // Pick the highest rendition at or below the target, else the lowest available.
    RenditionDescriptor? best;
    for (final rendition in sorted) {
      if ((rendition.bitrate ?? 0) <= targetBitrate) {
        best = rendition;
      } else {
        break;
      }
    }
    return best ?? sorted.first;
  }

  List<QualityPreset> availablePresets({
    required PlaybackDescriptor descriptor,
    required PlaybackMode mode,
    bool dataSaver = false,
  }) {
    if (dataSaver && mode == PlaybackMode.video) {
      return [QualityPreset.minimal];
    }
    final count = mode == PlaybackMode.video
        ? descriptor.videoRenditions.length
        : descriptor.audioRenditions.length;
    if (count == 0) return const [];
    if (count == 1) return const [QualityPreset.minimal];
    return QualityPreset.values;
  }
}
