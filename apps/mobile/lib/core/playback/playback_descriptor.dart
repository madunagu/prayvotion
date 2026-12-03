import 'unified_media_player.dart';

/// Server playback descriptor (plan §11.0.1). Contains rendition metadata and
/// short-lived signed URLs; it is re-fetched before expiry, never cached as a
/// permanent playback URL.
class PlaybackDescriptor {
  final String mediaId;
  final Duration duration;
  final int packageVersion;
  final Set<PlaybackMode> availableModes;
  final String manifestUrl;
  final Duration expiresIn;
  final List<RenditionDescriptor> audioRenditions;
  final List<RenditionDescriptor> videoRenditions;
  final bool transcriptAvailable;
  final int? transcriptVersion;
  final bool downloadEntitlement;

  const PlaybackDescriptor({
    required this.mediaId,
    required this.duration,
    required this.packageVersion,
    required this.availableModes,
    required this.manifestUrl,
    required this.expiresIn,
    this.audioRenditions = const [],
    this.videoRenditions = const [],
    this.transcriptAvailable = false,
    this.transcriptVersion,
    this.downloadEntitlement = false,
  });

  factory PlaybackDescriptor.fromJson(Map<String, dynamic> json) {
    final manifest = (json['manifest'] as Map?) ?? const {};
    List<RenditionDescriptor> list(String key) => ((json[key] as List?) ?? [])
        .map((e) => RenditionDescriptor.fromJson(e as Map<String, dynamic>))
        .toList();

    return PlaybackDescriptor(
      mediaId: json['media_id'] as String,
      duration: Duration(
        milliseconds: (json['duration_ms'] as num?)?.toInt() ?? 0,
      ),
      packageVersion: (json['package_version'] as num?)?.toInt() ?? 1,
      availableModes: ((json['available_modes'] as List?) ?? [])
          .map((m) => m == 'video' ? PlaybackMode.video : PlaybackMode.audio)
          .toSet(),
      manifestUrl: manifest['url'] as String? ?? '',
      expiresIn: Duration(
        seconds: (manifest['expires_in'] as num?)?.toInt() ?? 0,
      ),
      audioRenditions: list('audio_renditions'),
      videoRenditions: list('video_renditions'),
      transcriptAvailable:
          (json['transcript'] as Map?)?['available'] as bool? ?? false,
      transcriptVersion: (json['transcript'] as Map?)?['version'] as int?,
      downloadEntitlement: json['download_entitlement'] as bool? ?? false,
    );
  }
}

class RenditionDescriptor {
  final String id;
  final int? bitrate;
  final String? codec;
  final int? width;
  final int? height;

  const RenditionDescriptor({
    required this.id,
    this.bitrate,
    this.codec,
    this.width,
    this.height,
  });

  factory RenditionDescriptor.fromJson(Map<String, dynamic> json) =>
      RenditionDescriptor(
        id: json['id'] as String,
        bitrate: (json['bitrate'] as num?)?.toInt(),
        codec: json['codec'] as String?,
        width: (json['width'] as num?)?.toInt(),
        height: (json['height'] as num?)?.toInt(),
      );
}
