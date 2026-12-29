import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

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

/// Real file downloader used by the app: streams a short-lived signed URL to
/// `<documents>/downloads/<localAssetId>` with progress and cancellation.
/// Resume re-downloads from byte 0 with a fresh signed URL (the manager's
/// documented fallback); native Media3/AVAsset resumable HLS remains the
/// production upgrade path behind this same interface (plan §5.9).
class HttpPlatformDownloader implements PlatformDownloader {
  HttpPlatformDownloader({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  final Map<String, CancelToken> _tokens = {};

  static String _safeName(String localAssetId) =>
      localAssetId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  Future<File> _fileFor(String localAssetId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${_safeName(localAssetId)}');
  }

  /// Absolute path of a completed download file (for local playback).
  Future<String?> localPath(String localAssetId) async {
    final file = await _fileFor(localAssetId);
    return await file.exists() ? file.path : null;
  }

  @override
  Future<int> start({
    required String sourceUrl,
    required String localAssetId,
    void Function(int received, int total)? onProgress,
  }) async {
    final file = await _fileFor(localAssetId);
    final token = CancelToken();
    _tokens[localAssetId] = token;
    try {
      await _dio.download(
        sourceUrl,
        file.path,
        cancelToken: token,
        deleteOnError: false,
        onReceiveProgress: onProgress,
      );
      return await file.length();
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        throw const DownloadCancelledException();
      }
      rethrow;
    } finally {
      _tokens.remove(localAssetId);
    }
  }

  @override
  Future<void> pause(String localAssetId) async =>
      _tokens[localAssetId]?.cancel('paused');

  @override
  Future<int> resume(String localAssetId) async {
    final file = await _fileFor(localAssetId);
    return await file.exists() ? file.length() : 0;
  }

  @override
  Future<void> cancel(String localAssetId) async {
    _tokens[localAssetId]?.cancel('cancelled');
    await delete(localAssetId);
  }

  @override
  Future<void> delete(String localAssetId) async {
    final file = await _fileFor(localAssetId);
    if (await file.exists()) await file.delete();
  }
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
  @override
  String toString() => 'Download cancelled.';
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
