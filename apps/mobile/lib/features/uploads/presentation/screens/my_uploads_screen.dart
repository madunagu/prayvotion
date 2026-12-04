import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/api/api_providers.dart';

const _uploadStatesPrivate = {
  'created',
  'uploading',
  'verifying',
  'failed',
  'cancelled',
  'expired',
};

class MyUploadsScreen extends ConsumerStatefulWidget {
  const MyUploadsScreen({super.key});

  @override
  ConsumerState<MyUploadsScreen> createState() => _MyUploadsScreenState();
}

class _MyUploadsScreenState extends ConsumerState<MyUploadsScreen> {
  int _tab = 0; // 0 uploads, 1 submissions
  List<dynamic> _items = const [];
  String _status = 'idle';
  String _error = '';
  String _progress = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
    });
    try {
      final api = ref.read(apiClientProvider);
      final data = _tab == 0 ? await api.uploads() : await api.submissions();
      if (mounted) {
        setState(() {
          _items = data;
          _status = 'success';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = 'error';
          _error = '$error';
        });
      }
    }
  }

  Future<void> _startUpload() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'mp3',
        'm4a',
        'wav',
        'flac',
        'ogg',
        'mp4',
        'mov',
        'm4v',
      ],
    );
    if (picked.isEmpty) return;
    final file = picked.first;
    final path = file.path;
    final size = await file.length() ?? 0;
    if (path == null || size <= 0) return;

    final api = ref.read(apiClientProvider);
    try {
      setState(() => _progress = 'Requesting upload session…');
      final mime = _mimeFor(file.extension);
      final session = await api.createUpload(
        idempotencyKey: DateTime.now().microsecondsSinceEpoch.toString(),
        type: mime.startsWith('video') ? 'video' : 'audio',
        filename: file.name,
        mime: mime,
        size: size,
      );
      final id = session['id']?.toString() ?? '';

      setState(() => _progress = 'Requesting signed part URL…');
      final urls = await api.signUploadParts(id);
      if (urls.isEmpty) {
        throw const ApiException('No signed part URL returned.', 422);
      }

      setState(
        () => _progress = 'Uploading part 1 directly to object storage…',
      );
      final url = urls.entries.first.value;
      if (url.contains('storage.invalid')) {
        throw const ApiException(
          'Dev fake storage has no real signed URL. Session created; byte upload requires S3/MinIO.',
          0,
        );
      }
      final bytes = await File(path).readAsBytes();
      await Dio().put(
        url,
        data: bytes,
        options: Options(headers: {'Content-Type': 'application/octet-stream'}),
      );

      setState(() => _progress = 'Verifying and completing…');
      await api.completeUpload(id, [
        {'part_number': 1, 'etag': 'dev-part-etag'},
      ]);
      setState(
        () =>
            _progress = 'Upload complete. Draft will appear after processing.',
      );
      await _load();
    } catch (error) {
      setState(() {
        _progress = 'Upload paused: $error';
      });
    }
  }

  String _mimeFor(String? extension) => switch (extension?.toLowerCase()) {
    'mp3' => 'audio/mpeg',
    'm4a' => 'audio/x-m4a',
    'wav' => 'audio/wav',
    'flac' => 'audio/flac',
    'ogg' => 'audio/ogg',
    'mp4' => 'video/mp4',
    'mov' => 'video/quicktime',
    'm4v' => 'video/x-m4v',
    _ => 'application/octet-stream',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Uploads')),
      floatingActionButton: _tab == 0
          ? FloatingActionButton(
              onPressed: _startUpload,
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _progress.isEmpty
                  ? 'Uploads stay private until approved. Entered via Profile → My Uploads.'
                  : _progress,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Row(
            children: [
              ChoiceChip(
                label: const Text('Uploads'),
                selected: _tab == 0,
                onSelected: (_) {
                  setState(() => _tab = 0);
                  _load();
                },
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Submissions'),
                selected: _tab == 1,
                onSelected: (_) {
                  setState(() => _tab = 1);
                  _load();
                },
              ),
            ],
          ),
          Expanded(
            child: _status == 'loading'
                ? const Center(child: CircularProgressIndicator())
                : _status == 'error'
                ? Center(
                    child: Text(
                      'Error: $_error',
                      style: const TextStyle(color: Colors.red),
                    ),
                  )
                : _items.isEmpty
                ? const Center(child: Text('Nothing here yet.'))
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index] as Map;
                      final state =
                          (item['state'] ??
                                  item['editorial_status'] ??
                                  'unknown')
                              .toString();
                      final private = _uploadStatesPrivate.contains(state);
                      return ListTile(
                        title: Text(
                          item['original_filename']?.toString() ??
                              item['title']?.toString() ??
                              item['id']?.toString() ??
                              'Item',
                        ),
                        subtitle: Text('$state${private ? ' · private' : ''}'),
                        trailing: _tab == 1 && state == 'awaiting_submission'
                            ? TextButton(
                                onPressed: () async {
                                  await ref
                                      .read(apiClientProvider)
                                      .submitSubmission(item['id'].toString());
                                  _load();
                                },
                                child: const Text('Submit'),
                              )
                            : null,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
