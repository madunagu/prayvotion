import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'download_manager.dart';
import 'download_task_store.dart';
import 'platform_downloader.dart';

final downloadTaskStoreProvider = Provider<DownloadTaskStore>(
  (ref) => InMemoryDownloadTaskStore(),
);

/// Production binds a Drift-backed store and a Media3/AVAsset platform downloader.
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  return DownloadManager(
    ref.watch(downloadTaskStoreProvider),
    FakePlatformDownloader(),
  );
});
