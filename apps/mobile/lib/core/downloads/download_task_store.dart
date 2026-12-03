import 'download_record.dart';

/// Persistence boundary for download records. Production binds a Drift/SQLite
/// implementation; explicit downloads survive app restart (plan §12, §5.9).
abstract interface class DownloadTaskStore {
  Future<void> upsert(DownloadRecord record);
  Future<DownloadRecord?> read(String key);
  Future<List<DownloadRecord>> readAll();
  Future<void> remove(String key);
  Future<void> clear();
}

String downloadKey(DownloadRecord record) =>
    '${record.mediaId}:${record.mode.name}';

class InMemoryDownloadTaskStore implements DownloadTaskStore {
  final Map<String, DownloadRecord> _records = {};

  @override
  Future<void> upsert(DownloadRecord record) async =>
      _records[downloadKey(record)] = record;

  @override
  Future<DownloadRecord?> read(String key) async => _records[key];

  @override
  Future<List<DownloadRecord>> readAll() async => _records.values.toList();

  @override
  Future<void> remove(String key) async => _records.remove(key);

  @override
  Future<void> clear() async => _records.clear();
}
