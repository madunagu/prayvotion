import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'platform_downloader.dart';

/// Real byte-streaming downloader for signed object-storage URLs.
///
/// Files are written to a private app directory (never public storage), with
/// `.part` temp files and HTTP Range-based resume. Paths are returned unchanged
/// so `DownloadManager.localPlaybackSource` can hand them to the native player.
class HttpPlatformDownloader implements PlatformDownloader {
  HttpPlatformDownloader({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  final Map<String, CancelToken> _cancels = {};
  final Map<String, String> _urls = {};

  Future<String> _filePath(String localAssetId) async {
    if (localAssetId.startsWith('/')) return localAssetId;
    final dir = await getApplicationDocumentsDirectory();
    final safe = localAssetId.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
    final downloads = Directory('${dir.path}/downloads');
    if (!downloads.existsSync()) {
      downloads.createSync(recursive: true);
    }
    return '${downloads.path}/$safe';
  }

  @override
  Future<int> start({
    required String sourceUrl,
    required String localAssetId,
    void Function(int received, int total)? onProgress,
  }) async {
    final path = await _filePath(localAssetId);
    final file = File(path);
    final part = File('$path.part');
    final cancel = CancelToken();
    _cancels[localAssetId] = cancel;
    _urls[localAssetId] = sourceUrl;

    final parent = file.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }

    final existing = part.existsSync() ? part.lengthSync() : 0;
    final headers = <String, String>{};
    if (existing > 0) {
      headers['Range'] = 'bytes=$existing-';
    }

    try {
      await _dio.download(
        sourceUrl,
        part.path,
        cancelToken: cancel,
        options: Options(
          headers: headers.isEmpty ? null : headers,
          receiveTimeout: const Duration(minutes: 10),
          validateStatus: (status) => status != null && status < 500,
        ),
        onReceiveProgress: (received, total) {
          onProgress?.call(existing + received, total + existing);
        },
      );
      final response = await _dio.head(sourceUrl);
      final contentLength = int.tryParse(
        response.headers.value('content-length') ?? '',
      );
      if (contentLength != null && contentLength > 0) {
        final downloaded = part.lengthSync();
        if (downloaded < contentLength) {
          throw const FileSystemException('Download incomplete');
        }
      }
      if (file.existsSync()) {
        file.deleteSync();
      }
      part.renameSync(file.path);
      return file.lengthSync();
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        throw error;
      }
      // On 416 (range unsatisfiable) the part is already complete.
      if (error.response?.statusCode != 416) rethrow;
      if (file.existsSync()) file.deleteSync();
      part.renameSync(file.path);
      return file.lengthSync();
    } finally {
      _cancels.remove(localAssetId);
    }
  }

  @override
  Future<void> pause(String localAssetId) async {
    _cancels[localAssetId]?.cancel('paused');
    _cancels.remove(localAssetId);
  }

  @override
  Future<int> resume(String localAssetId) async {
    final url = _urls[localAssetId];
    if (url == null) {
      // A resumed download needs a fresh server-authorised URL; retry via
      // DownloadManager.retry with a new descriptor instead.
      final path = await _filePath(localAssetId);
      final part = File('$path.part');
      return part.existsSync() ? part.lengthSync() : 0;
    }
    return start(sourceUrl: url, localAssetId: localAssetId);
  }

  @override
  Future<void> cancel(String localAssetId) async {
    await pause(localAssetId);
    _urls.remove(localAssetId);
    final path = await _filePath(localAssetId);
    final part = File('$path.part');
    if (part.existsSync()) part.deleteSync();
  }

  @override
  Future<void> delete(String localAssetId) async {
    await cancel(localAssetId);
    final path = await _filePath(localAssetId);
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
  }
}
