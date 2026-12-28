import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/api_client.dart';
import '../api/api_providers.dart';
import '../downloads/download_manager.dart';
import '../downloads/download_providers.dart';
import '../downloads/download_record.dart';
import '../settings/settings_providers.dart';
import 'playback_descriptor.dart';
import 'playback_providers.dart';
import 'unified_media_player.dart';

/// Normalises an artist reference that may be a plain name (API pluck) or a
/// catalogue object (`{id, name}`).
String artistName(dynamic value) {
  if (value is Map) {
    return (value['name'] ?? value['title'] ?? '').toString();
  }
  return value?.toString() ?? '';
}

/// Best available still artwork for a media payload, in preference order:
/// uploaded thumbnail (image extraction worker), animated preview GIF
/// (video sources), then the timeline `image_url`. Direct media payloads
/// use `thumbnail_url`/`preview_gif_url`; timeline payloads nest them under
/// `data` and also expose a top-level `image_url`.
String artworkUrlOf(Map<String, dynamic> media) {
  final data = (media['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  for (final source in [media, data]) {
    for (final key in ['thumbnail_url', 'preview_gif_url', 'image_url']) {
      final value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
  }
  return '';
}

/// Builds a playable item from a media/timeline payload. The signed manifest
/// URL comes from the playback descriptor; UI never constructs URLs.
MediaPlaybackItem playbackItemFrom(
  Map<String, dynamic> media,
  Map<String, dynamic>? playback,
) {
  final manifest = (playback?['manifest'] as Map?) ?? const {};
  final artists =
      (((media['artists'] as List?) ?? const []).isNotEmpty
              ? ((media['artists'] as List?) ?? const [])
              : ((media['artist_names'] as List?) ?? const []))
          .map(artistName)
          .where((name) => name.isNotEmpty)
          .toList();
  final modes = ((playback?['available_modes'] as List?) ?? const [])
      .map((e) => e.toString())
      .toSet();
  return MediaPlaybackItem(
    mediaId: (media['id'] ?? media['media_id'] ?? '').toString(),
    title: media['title']?.toString() ?? 'Untitled',
    artistNames: artists,
    artworkUrl: artworkUrlOf(media),
    hasAudio: modes.isEmpty || modes.contains('audio'),
    hasVideo: modes.contains('video'),
    sourceUrl: manifest['url']?.toString(),
  );
}

Future<Map<String, dynamic>?> _descriptorFor(
  WidgetRef ref,
  String mediaId,
) async {
  if (mediaId.isEmpty) return null;
  try {
    return await ref.read(apiClientProvider).playback(mediaId);
  } catch (_) {
    return null;
  }
}

/// Loads [media] (optionally as part of [queue]) into the single app-level
/// player, binds its descriptor, applies a deep-link seek, plays, and opens
/// Now Playing. Returns false when there is nothing playable.
Future<bool> playMedia(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> media, {
  int? initialPositionMs,
  List<Map<String, dynamic>>? queue,
}) async {
  final items = queue ?? [media];
  final controller = ref.read(playbackControllerProvider);
  final built = <MediaPlaybackItem>[];
  PlaybackDescriptor? firstDescriptor;
  final startIndex = items.indexWhere(
    (m) =>
        (m['id'] ?? m['media_id'])?.toString() ==
        (media['id'] ?? media['media_id'])?.toString(),
  );
  for (final entry in items) {
    final id = (entry['id'] ?? entry['media_id'] ?? '').toString();
    final playback = await _descriptorFor(ref, id);
    built.add(playbackItemFrom(entry, playback));
    if (entry == media && playback != null) {
      try {
        firstDescriptor = PlaybackDescriptor.fromJson(playback);
      } catch (_) {
        firstDescriptor = null;
      }
    }
  }
  if (built.isEmpty) return false;
  await controller.loadQueue(
    built,
    startIndex: startIndex < 0 ? 0 : startIndex,
  );
  if (firstDescriptor != null) {
    await controller.applyDescriptor(
      firstDescriptor,
      initialPosition: initialPositionMs == null
          ? null
          : Duration(milliseconds: initialPositionMs),
    );
    if (initialPositionMs != null) {
      await controller.seek(Duration(milliseconds: initialPositionMs));
    }
  }
  await controller.play();
  // Fire-and-forget listening-history milestone (server coalesces/throttles;
  // plan §7.6). Only real ULID media ids are recorded.
  final startedId = built[startIndex < 0 ? 0 : startIndex].mediaId;
  if (RegExp(r'^[0-9A-HJKMNP-TV-Z]{26}$').hasMatch(startedId)) {
    unawaited(
      ref.read(apiClientProvider).recordPlay(startedId, 0).catchError((_) {}),
    );
  }
  if (context.mounted) context.push('/now-playing');
  return true;
}

/// Enqueues an audio download of published media via the signed descriptor
/// endpoint. Returns a user-facing result message.
Future<String> downloadMedia(WidgetRef ref, String mediaId) async {
  final api = ref.read(apiClientProvider);
  final settings = ref.read(appSettingsProvider).settings;
  final descriptor = await api.downloadDescriptor(
    mediaId,
    mode: 'audio',
    dataSaver: settings.dataSaver,
  );
  final url = descriptor['url']?.toString() ?? '';
  if (url.isEmpty) {
    throw const ApiException('No download URL returned for this media.', 422);
  }
  final manager = ref.read(downloadManagerProvider);
  manager.dataSaver = settings.toDataSaverPolicy();
  final ok = await manager.start(
    DownloadRequest(
      mediaId: mediaId,
      mode: DownloadMode.audio,
      rendition: descriptor['rendition_id']?.toString() ?? 'audio',
      localAssetId: '$mediaId-audio',
      signedUrl: url,
      totalBytes: (descriptor['size_bytes'] as num?)?.toInt() ?? 0,
      checksum: descriptor['checksum']?.toString(),
    ),
  );
  return ok ? 'Downloaded to this device.' : 'Download failed. Try again.';
}

/// Whether [mediaId] is in the signed-in user's likes (unknown → false).
Future<bool> fetchIsLiked(WidgetRef ref, String mediaId) async {
  try {
    final likes = await ref.read(apiClientProvider).likes();
    return likes.any(
      (raw) =>
          raw is Map && (raw['id'] ?? raw['media_id'])?.toString() == mediaId,
    );
  } catch (_) {
    return false;
  }
}
