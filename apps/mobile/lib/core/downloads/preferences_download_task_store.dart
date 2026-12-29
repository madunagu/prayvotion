import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'download_record.dart';
import 'download_task_store.dart';

/// Persistent download task store backed by SharedPreferences JSON.
/// Explicit downloads survive app restarts while remaining device-local only.
class PreferencesDownloadTaskStore implements DownloadTaskStore {
  PreferencesDownloadTaskStore(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'prayvotion_download_tasks';

  Map<String, Map<String, Object?>> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) =>
            MapEntry(key.toString(), (value as Map).cast<String, Object?>()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<String, Map<String, Object?>> records) =>
      _prefs.setString(_key, jsonEncode(records));

  @override
  Future<void> upsert(DownloadRecord record) async {
    final records = _read();
    records[downloadKey(record)] = record.toMap();
    await _write(records);
  }

  @override
  Future<DownloadRecord?> read(String key) async {
    final map = _read()[key];
    return map == null ? null : DownloadRecord.fromMap(map);
  }

  @override
  Future<List<DownloadRecord>> readAll() async =>
      _read().values.map(DownloadRecord.fromMap).toList();

  @override
  Future<void> remove(String key) async {
    final records = _read();
    records.remove(key);
    await _write(records);
  }

  @override
  Future<void> clear() => _prefs.remove(_key);
}
