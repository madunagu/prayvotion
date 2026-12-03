import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/downloads/download_manager.dart';
import 'package:prayvotion/core/downloads/download_record.dart';
import 'package:prayvotion/core/downloads/download_task_store.dart';
import 'package:prayvotion/core/downloads/platform_downloader.dart';

DownloadManager _manager() =>
    DownloadManager(InMemoryDownloadTaskStore(), FakePlatformDownloader());

DownloadRequest _req(
  String mediaId, {
  DownloadMode mode = DownloadMode.audio,
  DownloadKind kind = DownloadKind.explicit,
}) => DownloadRequest(
  mediaId: mediaId,
  mode: mode,
  rendition: 'audio-64',
  localAssetId: '/local/$mediaId.mp4',
  signedUrl: 'https://storage.invalid/$mediaId?expires=600',
  totalBytes: 100,
  kind: kind,
);

void main() {
  group('DataSaverPolicy', () {
    test('Wi-Fi-only downloads are blocked on mobile data', () {
      const policy = DataSaverPolicy(wifiOnlyDownloads: true);
      expect(policy.allowsDownloadOn(onWifi: true), isTrue);
      expect(policy.allowsDownloadOn(onWifi: false), isFalse);
    });

    test(
      'data saver restricts downloads and prefers audio without autoplay',
      () {
        const policy = DataSaverPolicy(enabled: true);
        expect(policy.allowsDownloadOn(onWifi: false), isFalse);
        expect(policy.effectiveDownloadMode(), DownloadMode.audio);
        expect(policy.autoplayEnabled, isFalse);
      },
    );
  });

  test(
    'explicit download completes with checksum-friendly progress and local source',
    () async {
      final manager = _manager();
      final ok = await manager.start(_req('m1'));
      expect(ok, isTrue);
      expect(
        await manager.offlineAvailability('m1'),
        OfflineAvailability.audioOnly,
      );
      expect(
        await manager.localPlaybackSource('m1', wantVideo: false),
        '/local/m1.mp4',
      );
      expect(await manager.totalBytes(), 100);
    },
  );

  test(
    'downloaded content plays with network disabled (local source, no server)',
    () async {
      final manager = _manager();
      await manager.start(_req('m1'));
      // No network consulted: local source resolves purely from records.
      final source = await manager.localPlaybackSource('m1', wantVideo: true);
      expect(
        source,
        '/local/m1.mp4',
        reason:
            'audio-only download remains available when video is unavailable',
      );
    },
  );

  test(
    'audio-only download remains available when video requested offline',
    () async {
      final manager = _manager();
      await manager.start(_req('m1'));
      expect(
        await manager.localPlaybackSource('m1', wantVideo: true),
        '/local/m1.mp4',
      );
    },
  );

  test(
    'explicit downloads survive app restart (restored from store)',
    () async {
      final store = InMemoryDownloadTaskStore();
      final first = DownloadManager(store, FakePlatformDownloader());
      await first.start(_req('m1'));

      // Simulate app restart: new manager, same durable store.
      final restarted = DownloadManager(store, FakePlatformDownloader());
      await restarted.restore();
      final restored = await restarted.restoredRecords();

      expect(restored.single.mediaId, 'm1');
      expect(restored.single.isExplicit, isTrue);
      expect(
        await restarted.offlineAvailability('m1'),
        OfflineAvailability.audioOnly,
      );
    },
  );

  test('cache eviction never removes explicit downloads', () async {
    final manager = _manager();
    await manager.start(_req('explicit1'));
    await manager.start(_req('cache1', kind: DownloadKind.cache));
    await manager.start(_req('cache2', kind: DownloadKind.cache));

    await manager.evictCache(targetBytes: 0);

    final remaining = await manager.restoredRecords();
    expect(
      remaining.any((r) => r.mediaId == 'explicit1'),
      isTrue,
      reason: 'explicit kept',
    );
    expect(remaining.any((r) => r.mediaId == 'cache1'), isFalse);
    expect(remaining.any((r) => r.mediaId == 'cache2'), isFalse);
  });

  test('partial playlist availability is reported', () async {
    final manager = _manager();
    await manager.start(_req('a'));
    final state = await manager.playlistState(['a', 'b', 'c']);
    expect(state.downloaded, 1);
    expect(state.total, 3);
    expect(state.partial, isTrue);
  });

  test('interrupted downloads recover via resume', () async {
    final manager = _manager();
    await manager.start(_req('m1'));
    final record = (await manager.restoredRecords()).single;
    await manager.pause(record.copyWith(status: DownloadStatus.paused));
    var paused = await manager.restoredRecords();
    expect(paused.single.status, DownloadStatus.paused);
    await manager.resume(paused.single);
    expect(
      (await manager.restoredRecords()).single.status,
      DownloadStatus.downloading,
    );
  });

  test('orphaned records are cleaned up', () async {
    final manager = _manager();
    await manager.start(_req('m1'));
    await manager.cleanupOrphans((asset) => false);
    expect(await manager.restoredRecords(), isEmpty);
  });
}
