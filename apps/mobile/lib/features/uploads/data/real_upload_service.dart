import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';

class PersistedUploadTask {
  PersistedUploadTask({
    required this.sessionId,
    required this.idempotencyKey,
    required this.localPath,
    required this.filename,
    required this.mime,
    required this.type,
    required this.size,
    required this.partSize,
    required this.totalParts,
    required this.completedParts,
    required this.createdAt,
    this.status = 'uploading',
  });

  final String sessionId;
  final String idempotencyKey;
  final String localPath;
  final String filename;
  final String mime;
  final String type;
  final int size;
  final int partSize;
  final int totalParts;
  final Map<int, String> completedParts;
  final DateTime createdAt;
  String status;

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'idempotencyKey': idempotencyKey,
    'localPath': localPath,
    'filename': filename,
    'mime': mime,
    'type': type,
    'size': size,
    'partSize': partSize,
    'totalParts': totalParts,
    'completedParts': {
      for (final e in completedParts.entries) e.key.toString(): e.value,
    },
    'createdAt': createdAt.toIso8601String(),
    'status': status,
  };

  factory PersistedUploadTask.fromJson(Map<String, dynamic> json) =>
      PersistedUploadTask(
        sessionId: json['sessionId']?.toString() ?? '',
        idempotencyKey: json['idempotencyKey']?.toString() ?? '',
        localPath: json['localPath']?.toString() ?? '',
        filename: json['filename']?.toString() ?? '',
        mime: json['mime']?.toString() ?? 'application/octet-stream',
        type: json['type']?.toString() ?? 'audio',
        size: (json['size'] as num?)?.toInt() ?? 0,
        partSize: (json['partSize'] as num?)?.toInt() ?? 8 * 1024 * 1024,
        totalParts: (json['totalParts'] as num?)?.toInt() ?? 1,
        completedParts: ((json['completedParts'] as Map?) ?? const {}).map(
          (key, value) => MapEntry(int.parse(key.toString()), value.toString()),
        ),
        createdAt:
            DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
            DateTime.now(),
        status: json['status']?.toString() ?? 'uploading',
      );
}

class UploadProgress {
  const UploadProgress({
    required this.uploadedBytes,
    required this.totalBytes,
    required this.completedParts,
    required this.totalParts,
    required this.message,
  });
  final int uploadedBytes;
  final int totalBytes;
  final int completedParts;
  final int totalParts;
  final String message;

  double get fraction =>
      totalBytes <= 0 ? 0 : (uploadedBytes / totalBytes).clamp(0, 1);
}

/// Real multipart uploader: session → signed part URLs → direct PUTs to object
/// storage (never through Laravel) → idempotent completion. Tasks persist locally
/// so app restart can reconcile with authoritative server state and resume.
class RealUploadService {
  RealUploadService(this._api);

  final ApiClient _api;
  final Dio _dio = Dio();
  CancelToken? _activeToken;
  static const _storageKey = 'prayvotion_upload_tasks_v1';

  Future<List<PersistedUploadTask>> tasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_storageKey) ?? const [];
    return raw
        .map(
          (item) => PersistedUploadTask.fromJson(
            (jsonDecode(item) as Map).cast<String, dynamic>(),
          ),
        )
        .toList();
  }

  Future<void> _save(List<PersistedUploadTask> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _storageKey,
      tasks.map((task) => jsonEncode(task.toJson())).toList(),
    );
  }

  Future<void> _upsert(PersistedUploadTask task) async {
    final existing = await tasks();
    final index = existing.indexWhere((t) => t.sessionId == task.sessionId);
    if (index >= 0) {
      existing[index] = task;
    } else {
      existing.add(task);
    }
    await _save(existing);
  }

  Future<void> _remove(String sessionId) async {
    final existing = await tasks();
    existing.removeWhere((t) => t.sessionId == sessionId);
    await _save(existing);
  }

  Future<String> _sha256File(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();

  Future<String> _sha256Part(File file, int offset, int length) async {
    return (await sha256.bind(file.openRead(offset, offset + length)).first)
        .toString();
  }

  Future<PersistedUploadTask> start(
    File file, {
    required String filename,
    required String mime,
    required String type,
    void Function(UploadProgress)? onProgress,
  }) async {
    final size = await file.length();
    onProgress?.call(
      UploadProgress(
        uploadedBytes: 0,
        totalBytes: size,
        completedParts: 0,
        totalParts: 0,
        message: 'Computing checksum…',
      ),
    );
    final checksum = await _sha256File(file);
    final session = await _api.createUpload(
      idempotencyKey: DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      filename: filename,
      mime: mime,
      size: size,
      checksum: checksum,
    );

    final task = PersistedUploadTask(
      sessionId: session['id']?.toString() ?? '',
      idempotencyKey:
          session['idempotency_key']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      localPath: file.path,
      filename: filename,
      mime: mime,
      type: type,
      size: size,
      partSize: (session['part_size'] as num?)?.toInt() ?? 8 * 1024 * 1024,
      totalParts: (session['total_parts'] as num?)?.toInt() ?? 1,
      completedParts: {},
      createdAt: DateTime.now().toUtc(),
    );
    await _upsert(task);
    await upload(task, onProgress: onProgress);

    return task;
  }

  /// Reconciles with the server (which parts are stored), then uploads the rest.
  Future<PersistedUploadTask> resume(
    PersistedUploadTask task, {
    void Function(UploadProgress)? onProgress,
  }) async {
    try {
      final state = await _api.uploadState(task.sessionId);
      final completed = state['completed_parts'] as List? ?? const [];
      for (final raw in completed) {
        if (raw is Map) {
          final number = (raw['part_number'] as num?)?.toInt();
          if (number != null) {
            task.completedParts[number] = (raw['etag'] ?? '').toString();
          }
        }
      }
    } catch (_) {
      // Keep locally recorded progress if reconciliation is unavailable.
    }
    task.status = 'uploading';
    await _upsert(task);
    return upload(task, onProgress: onProgress);
  }

  void pause() => _activeToken?.cancel('Paused by user');

  Future<PersistedUploadTask> upload(
    PersistedUploadTask task, {
    void Function(UploadProgress)? onProgress,
  }) async {
    final token = CancelToken();
    _activeToken = token;
    final file = File(task.localPath);
    var uploaded = task.completedParts.keys.fold<int>(
      0,
      (sum, part) => sum + _partLength(task, part),
    );

    void emit(String message) => onProgress?.call(
      UploadProgress(
        uploadedBytes: uploaded,
        totalBytes: task.size,
        completedParts: task.completedParts.length,
        totalParts: task.totalParts,
        message: message,
      ),
    );

    try {
      emit('Requesting signed part URLs…');
      var nextPart = 1;
      while (nextPart <= task.totalParts) {
        final missing = [
          for (var part = nextPart; part <= task.totalParts; part++)
            if (!task.completedParts.containsKey(part)) part,
        ];
        if (missing.isEmpty) break;

        final batch = missing.take(5).toList();
        final urls = await _api.signUploadParts(
          task.sessionId,
          from: batch.first,
          count: batch.length,
        );

        // Bounded concurrency of 3 per batch.
        for (var i = 0; i < batch.length; i += 3) {
          final chunk = batch.skip(i).take(3).toList();
          await Future.wait(
            chunk.map((part) async {
              final url = urls[part];
              if (url == null) {
                throw ApiException('Missing signed URL for part $part', 422);
              }
              final offset = (part - 1) * task.partSize;
              final length = _partLength(task, part);
              final response = await _dio.put<dynamic>(
                url,
                data: file.openRead(offset, offset + length),
                options: Options(
                  headers: {
                    'Content-Type': 'application/octet-stream',
                    'Content-Length': length.toString(),
                  },
                ),
                cancelToken: token,
              );

              final header = response.headers.value('etag')?.trim();
              final etag = (header != null && header.isNotEmpty)
                  ? header
                  : '"${await _sha256Part(file, offset, length)}"';
              task.completedParts[part] = etag;
              uploaded += length;
              emit('Uploaded part $part of ${task.totalParts}…');
            }),
          );
          await _upsert(task);
        }
        nextPart = batch.last + 1;
      }

      emit('Verifying and completing…');
      final parts =
          task.completedParts.entries
              .map<Map<String, dynamic>>(
                (e) => {'part_number': e.key, 'etag': e.value},
              )
              .toList()
            ..sort(
              (a, b) =>
                  (a['part_number'] as int).compareTo(b['part_number'] as int),
            );
      await _api.completeUpload(task.sessionId, parts);
      task.status = 'completed';
      await _remove(task.sessionId);
      emit('Upload complete. Draft will appear after processing.');
      return task;
    } catch (error) {
      task.status = token.isCancelled ? 'paused' : 'failed';
      await _upsert(task);
      if (token.isCancelled) {
        emit('Paused. Resume when ready.');
        return task;
      }
      rethrow;
    } finally {
      if (identical(_activeToken, token)) _activeToken = null;
    }
  }

  Future<void> cancel(PersistedUploadTask task) async {
    _activeToken?.cancel('Cancelled by user');
    try {
      await _api.cancelUpload(task.sessionId);
    } catch (_) {}
    await _remove(task.sessionId);
  }

  int _partLength(PersistedUploadTask task, int part) {
    final offset = (part - 1) * task.partSize;
    if (offset >= task.size) return 0;
    final remaining = task.size - offset;
    return remaining < task.partSize ? remaining : task.partSize;
  }
}
