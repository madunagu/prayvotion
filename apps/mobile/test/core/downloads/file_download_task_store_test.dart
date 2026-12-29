import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/downloads/download_record.dart';
import 'package:prayvotion/core/downloads/file_download_task_store.dart';

DownloadRecord _record(String mediaId, DownloadStatus status) => DownloadRecord(
  mediaId: mediaId,
  mode: DownloadMode.audio,
  rendition: 'audio-64',
  localAssetId: '$mediaId-audio',
  status: status,
  bytesReceived: 128,
  totalBytes: 256,
  checksum: 'abc123',
  createdAt: DateTime.utc(2026, 1, 1, 12),
);

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('prayvotion_store_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('records survive a new store instance (app restart)', () async {
    final first = FileDownloadTaskStore(directory: dir);
    await first.upsert(_record('m1', DownloadStatus.completed));

    final second = FileDownloadTaskStore(directory: dir);
    final restored = await second.readAll();

    expect(restored, hasLength(1));
    expect(restored.single.mediaId, 'm1');
    expect(restored.single.status, DownloadStatus.completed);
    expect(restored.single.checksum, 'abc123');
    expect(restored.single.localAssetId, 'm1-audio');
  });

  test('upsert replaces by media/mode key and remove deletes it', () async {
    final store = FileDownloadTaskStore(directory: dir);
    await store.upsert(_record('m1', DownloadStatus.downloading));
    await store.upsert(_record('m1', DownloadStatus.completed));
    expect(await store.readAll(), hasLength(1));
    expect((await store.read('m1:audio'))?.status, DownloadStatus.completed);

    await store.remove('m1:audio');
    expect(await store.readAll(), isEmpty);
  });
}
