import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'download_manager.dart';
import 'download_task_store.dart';
// import 'http_platform_downloader.dart';
import 'platform_downloader.dart';
import 'preferences_download_task_store.dart';

final downloadTaskStoreProvider = Provider<DownloadTaskStore>((ref) {
  // Synchronous access is guaranteed because main() calls
  // SharedPreferences.setMockInitialValues or ensureInitialized via the
  // platform plugin before the app widget is built.
  final prefs = ref.watch(sharedPreferencesProvider);
  return PreferencesDownloadTaskStore(prefs);
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Override sharedPreferencesProvider in main()');
});

/// Real signed-URL byte streaming with durable local task records.
/// Tests override this provider with [FakePlatformDownloader].
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  return DownloadManager(
    ref.watch(downloadTaskStoreProvider),
    ref.watch(platformDownloaderProvider),
  );
});

final platformDownloaderProvider = Provider<PlatformDownloader>(
  (ref) => HttpPlatformDownloader(),
);
