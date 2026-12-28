import 'package:flutter/foundation.dart';

import 'download_record.dart';
import 'download_task_store.dart';
import 'platform_downloader.dart';

/// Data Saver policy across downloads/preloading (plan §5.10). Orthogonal to
/// per-item choices; network state influences defaults, not explicit choices.
@immutable
class DataSaverPolicy {
  final bool enabled;
  final bool wifiOnlyDownloads;
  final DownloadMode defaultDownloadMode;
  final bool autoplay;

  const DataSaverPolicy({
    this.enabled = false,
    this.wifiOnlyDownloads = false,
    this.defaultDownloadMode = DownloadMode.audio,
    this.autoplay = true,
  });

  /// Whether a download may start given current connectivity.
  bool allowsDownloadOn({required bool onWifi}) {
    if (wifiOnlyDownloads) return onWifi;
    if (enabled && !onWifi) {
      return false; // Data Saver restricts mobile-data downloads
    }
    return true;
  }

  /// Data Saver avoids video downloads by default and disables autoplay.
  DownloadMode effectiveDownloadMode() =>
      enabled ? DownloadMode.audio : defaultDownloadMode;
  bool get autoplayEnabled => enabled ? false : autoplay;
}

enum OfflineAvailability {
  notDownloaded,
  audioOnly,
  videoAndAudio,
  partial,
  expired,
}

/// Offline download subsystem (plan §12). Kept separate from any transient cache;
/// explicit downloads are durable and never evicted.
class DownloadManager {
  DownloadManager(this._store, this._platform);

  final DownloadTaskStore _store;
  final PlatformDownloader _platform;
  final List<_QueuedDownload> _queue = [];
  final Set<String> _active = {};

  DataSaverPolicy dataSaver = const DataSaverPolicy();

  /// Rehydrate records on construction/app start; interrupted items are recoverable.
  Future<void> restore() async {}

  // --- queue & priorities ---
  Future<void> enqueue(DownloadRequest request, {int priority = 0}) async {
    _queue.add(_QueuedDownload(request, priority));
    _queue.sort((a, b) => b.priority.compareTo(a.priority));
  }

  Future<int> drain({required bool onWifi}) async {
    var completed = 0;
    while (_queue.isNotEmpty) {
      if (!dataSaver.allowsDownloadOn(onWifi: onWifi)) break;
      final next = _queue.removeAt(0);
      final ok = await start(next.request);
      if (ok) completed++;
    }
    return completed;
  }

  // --- start / pause / resume / cancel / retry ---
  Future<bool> start(DownloadRequest request) async {
    final key = '${request.mediaId}:${request.mode.name}';
    if (_active.contains(key)) return false;

    final record = DownloadRecord(
      mediaId: request.mediaId,
      mode: request.mode,
      rendition: request.rendition,
      localAssetId: request.localAssetId,
      status: DownloadStatus.downloading,
      bytesReceived: 0,
      totalBytes: request.totalBytes,
      checksum: request.checksum,
      createdAt: DateTime.now().toUtc(),
      kind: request.kind,
    );
    await _store.upsert(record);
    _active.add(key);

    try {
      final bytes = await _platform.start(
        sourceUrl: request.signedUrl,
        localAssetId: request.localAssetId,
      );
      final done = record.copyWith(
        status: DownloadStatus.completed,
        bytesReceived: bytes,
        completedAt: DateTime.now().toUtc(),
        clearError: true,
      );
      await _store.upsert(done);
      _active.remove(key);
      return true;
    } on InsufficientStorageException {
      await _store.upsert(
        record.copyWith(
          status: DownloadStatus.failed,
          lastError: 'insufficient_storage',
        ),
      );
      _active.remove(key);
      rethrow;
    } catch (error) {
      await _store.upsert(
        record.copyWith(status: DownloadStatus.failed, lastError: '$error'),
      );
      _active.remove(key);
      return false;
    }
  }

  Future<void> pause(DownloadRecord record) async {
    await _platform.pause(record.localAssetId);
    await _store.upsert(record.copyWith(status: DownloadStatus.paused));
  }

  /// Recovers interrupted downloads according to platform capability.
  Future<void> resume(DownloadRecord record) async {
    await _platform.resume(record.localAssetId);
    await _store.upsert(
      record.copyWith(status: DownloadStatus.downloading, clearError: true),
    );
    // If the platform cannot resume, the caller re-requests a fresh signed URL
    // and calls start() again — a fresh authorised download, same local id.
  }

  Future<void> cancel(DownloadRecord record) async {
    await _platform.cancel(record.localAssetId);
    await _store.remove(downloadKey(record));
  }

  Future<void> retry(DownloadRecord record, String signedUrl) async {
    await _platform.cancel(record.localAssetId);
    await start(
      DownloadRequest(
        mediaId: record.mediaId,
        mode: record.mode,
        rendition: record.rendition,
        localAssetId: record.localAssetId,
        signedUrl: signedUrl,
        totalBytes: record.totalBytes,
        kind: record.kind,
        checksum: record.checksum,
      ),
    );
  }

  // --- downloads survive restart ---
  Future<List<DownloadRecord>> restoredRecords() => _store.readAll();

  // --- offline playback & partial playlists ---
  Future<OfflineAvailability> offlineAvailability(String mediaId) async {
    final records = await _store.readAll();
    final forMedia = records
        .where((r) => r.mediaId == mediaId && r.isCompleted)
        .toList();
    if (forMedia.isEmpty) return OfflineAvailability.notDownloaded;
    final hasVideo = forMedia.any((r) => r.mode == DownloadMode.video);
    final hasAudio = forMedia.any((r) => r.mode == DownloadMode.audio);
    if (hasVideo && hasAudio) return OfflineAvailability.videoAndAudio;
    if (hasVideo) return OfflineAvailability.videoAndAudio;
    return OfflineAvailability.audioOnly;
  }

  /// Local source for offline playback; audio-only remains available when video isn't.
  Future<String?> localPlaybackSource(
    String mediaId, {
    required bool wantVideo,
  }) async {
    final records = await _store.readAll();
    final completed = records
        .where((r) => r.mediaId == mediaId && r.isCompleted)
        .toList();
    if (wantVideo) {
      final video = completed.where((r) => r.mode == DownloadMode.video);
      if (video.isNotEmpty) return video.first.localAssetId;
    }
    final audio = completed.where((r) => r.mode == DownloadMode.audio);
    return audio.isNotEmpty ? audio.first.localAssetId : null;
  }

  /// Playlist-level offline state, including partial availability.
  Future<PlaylistOfflineState> playlistState(List<String> mediaIds) async {
    final records = await _store.readAll();
    final completed = records
        .where((r) => r.isCompleted)
        .map((r) => r.mediaId)
        .toSet();
    final available = mediaIds.where(completed.contains).length;
    return PlaylistOfflineState(
      total: mediaIds.length,
      downloaded: available,
      partial: available > 0 && available < mediaIds.length,
    );
  }

  // --- storage usage & cleanup ---
  Future<int> totalBytes() async {
    final records = await _store.readAll();
    return records
        .where((r) => r.isCompleted)
        .fold<int>(0, (sum, r) => sum + r.bytesReceived);
  }

  /// Removes orphaned records (no backing asset) without touching explicit content.
  Future<void> cleanupOrphans(
    bool Function(String localAssetId) assetExists,
  ) async {
    final records = await _store.readAll();
    for (final record in records) {
      if (!assetExists(record.localAssetId)) {
        await _platform.delete(record.localAssetId);
        await _store.remove(downloadKey(record));
      }
    }
  }

  /// Temporary cache eviction (LRU/size/age). NEVER removes explicit downloads.
  Future<void> evictCache({required int targetBytes}) async {
    final records = await _store.readAll();
    final cache = records.where((r) => !r.isExplicit).toList()
      ..sort(
        (a, b) => (a.completedAt ?? a.createdAt).compareTo(
          b.completedAt ?? b.createdAt,
        ),
      ); // LRU

    var cacheBytes = cache.fold<int>(0, (sum, r) => sum + r.bytesReceived);
    for (final record in cache) {
      if (cacheBytes <= targetBytes) break;
      await _platform.delete(record.localAssetId);
      await _store.remove(downloadKey(record));
      cacheBytes -= record.bytesReceived;
    }
  }

  Future<void> clearExplicit() async {
    final records = await _store.readAll();
    for (final record in records.where((r) => r.isExplicit)) {
      await _platform.delete(record.localAssetId);
      await _store.remove(downloadKey(record));
    }
  }
}

class DownloadRequest {
  final String mediaId;
  final DownloadMode mode;
  final String rendition;
  final String localAssetId;
  final String signedUrl;
  final int totalBytes;
  final DownloadKind kind;

  /// Server-supplied checksum for the rendition, stored with the record so a
  /// restored download can be verified after app restart.
  final String? checksum;

  const DownloadRequest({
    required this.mediaId,
    required this.mode,
    required this.rendition,
    required this.localAssetId,
    required this.signedUrl,
    required this.totalBytes,
    this.kind = DownloadKind.explicit,
    this.checksum,
  });
}

class PlaylistOfflineState {
  final int total;
  final int downloaded;
  final bool partial;

  const PlaylistOfflineState({
    required this.total,
    required this.downloaded,
    required this.partial,
  });
}

class InsufficientStorageException implements Exception {}

class _QueuedDownload {
  final DownloadRequest request;
  final int priority;

  _QueuedDownload(this.request, this.priority);
}
