import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'download_record.dart';
import 'download_task_store.dart';

/// Durable [DownloadTaskStore] backed by a JSON file in the app documents
/// directory, so explicit downloads survive app restart (plan §5.9/§12).
///
/// Drift/SQLite remains the target store once code generation is wired
/// (see PROGRESS `[!]`); the interface is the contract, not the format.
/// Writes are whole-file and infrequent (record lifecycle changes only).
class FileDownloadTaskStore implements DownloadTaskStore {
  FileDownloadTaskStore({Directory? directory}) : _directory = directory;

  final Directory? _directory;
  Map<String, DownloadRecord>? _cache;

  Future<Directory> _dir() async =>
      _directory ?? await getApplicationDocumentsDirectory();

  Future<File> _file() async {
    final dir = await _dir();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/prayvotion_downloads.json');
  }

  Future<Map<String, DownloadRecord>> _load() async {
    if (_cache != null) return _cache!;
    final records = <String, DownloadRecord>{};
    try {
      final file = await _file();
      if (await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          for (final item in (jsonDecode(raw) as List).cast<Map>()) {
            final record = DownloadRecord.fromMap(item.cast<String, dynamic>());
            records[downloadKey(record)] = record;
          }
        }
      }
    } catch (_) {
      // Corrupt/unreadable store: start empty rather than crash the app;
      // the server remains the authority and records can be re-created.
    }
    _cache = records;
    return records;
  }

  Future<void> _save(Map<String, DownloadRecord> records) async {
    _cache = records;
    final file = await _file();
    await file.writeAsString(
      jsonEncode(records.values.map((r) => r.toMap()).toList()),
      flush: true,
    );
  }

  @override
  Future<void> upsert(DownloadRecord record) async {
    final records = await _load();
    records[downloadKey(record)] = record;
    await _save(records);
  }

  @override
  Future<DownloadRecord?> read(String key) async => (await _load())[key];

  @override
  Future<List<DownloadRecord>> readAll() async =>
      (await _load()).values.toList();

  @override
  Future<void> remove(String key) async {
    final records = await _load();
    records.remove(key);
    await _save(records);
  }

  @override
  Future<void> clear() async => _save(<String, DownloadRecord>{});
}
