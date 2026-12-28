import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'download_manager.dart';
import 'download_task_store.dart';
import 'file_download_task_store.dart';
import 'platform_downloader.dart';

/// Explicit downloads survive restart via [FileDownloadTaskStore].
final downloadTaskStoreProvider = Provider<DownloadTaskStore>(
  (ref) => FileDownloadTaskStore(),
);

/// Real HTTP file downloader; native Media3/AVAsset offline-HLS binds here
/// later behind [PlatformDownloader] without touching manager logic.
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  return DownloadManager(
    ref.watch(downloadTaskStoreProvider),
    HttpPlatformDownloader(),
  );
});
