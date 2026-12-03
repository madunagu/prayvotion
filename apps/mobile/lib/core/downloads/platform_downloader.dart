/// Native byte-streaming + resume boundary. Production binds Android Media3
/// DownloadManager/DownloadService and iOS AVAssetDownloadURLSession offline HLS;
/// nothing native is required by [DownloadManager] logic (plan §12).
abstract interface class PlatformDownloader {
  /// Downloads a signed source into [localAssetId]; returns final bytes received.
  Future<int> start({
    required String sourceUrl,
    required String localAssetId,
    void Function(int received, int total)? onProgress,
  });

  Future<void> pause(String localAssetId);
  Future<int> resume(String localAssetId);
  Future<void> cancel(String localAssetId);
  Future<void> delete(String localAssetId);
}

class FakePlatformDownloader implements PlatformDownloader {
  final Map<String, bool> _active = {};

  @override
  Future<int> start({
    required String sourceUrl,
    required String localAssetId,
    void Function(int received, int total)? onProgress,
  }) async {
    _active[localAssetId] = true;
    onProgress?.call(50, 100);
    onProgress?.call(100, 100);
    return 100;
  }

  @override
  Future<void> pause(String localAssetId) async =>
      _active[localAssetId] = false;

  @override
  Future<int> resume(String localAssetId) async {
    _active[localAssetId] = true;
    return 100;
  }

  @override
  Future<void> cancel(String localAssetId) async =>
      _active.remove(localAssetId);

  @override
  Future<void> delete(String localAssetId) async =>
      _active.remove(localAssetId);
}
