import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/real_upload_service.dart';

const _uploadStatesPrivate = {
  'created',
  'uploading',
  'verifying',
  'failed',
  'cancelled',
  'expired',
  'paused',
};

class MyUploadsScreen extends ConsumerStatefulWidget {
  const MyUploadsScreen({super.key});

  @override
  ConsumerState<MyUploadsScreen> createState() => _MyUploadsScreenState();
}

class _MyUploadsScreenState extends ConsumerState<MyUploadsScreen> {
  int _tab = 0; // 0 uploads, 1 submissions
  List<dynamic> _items = const [];
  List<PersistedUploadTask> _tasks = const [];
  String _status = 'idle';
  String _error = '';
  double? _progressFraction;
  String _progress = '';

  late final RealUploadService _uploader = RealUploadService(
    ref.read(apiClientProvider),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _onProgress(UploadProgress progress) {
    if (!mounted) return;
    setState(() {
      _progressFraction = progress.fraction;
      _progress =
          '${progress.message} ${progress.completedParts}/${progress.totalParts} parts · ${(progress.fraction * 100).toStringAsFixed(0)}%';
    });
  }

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
    });
    try {
      final api = ref.read(apiClientProvider);
      final data = _tab == 0 ? await api.uploads() : await api.submissions();
      final persisted = await _uploader.tasks();
      if (mounted) {
        setState(() {
          _items = data;
          _tasks = persisted;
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

  Future<File?> _materialize(PlatformFile file) async {
    final path = file.path;
    if (path != null && path.isNotEmpty && !path.contains('://')) {
      return File(path);
    }
    // Content-URI picks: copy the stream to a temp file so offsets are seekable.
    final dir = await getTemporaryDirectory();
    final dest = File('${dir.path}/${file.name}');
    final sink = dest.openWrite();
    await for (final chunk in file.xFile.openRead()) {
      sink.add(chunk);
    }
    await sink.close();
    return dest;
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
    final pickedFile = picked.first;
    final file = await _materialize(pickedFile);
    if (file == null) return;

    final mime = _mimeFor(pickedFile.extension);
    try {
      setState(() => _progress = 'Requesting upload session…');
      await _uploader.start(
        file,
        filename: pickedFile.name,
        mime: mime,
        type: mime.startsWith('video') ? 'video' : 'audio',
        onProgress: _onProgress,
      );
      await _load();
    } catch (error) {
      if (mounted) setState(() => _progress = 'Upload paused: $error');
      await _load();
    }
  }

  Future<void> _resume(PersistedUploadTask task) async {
    try {
      await _uploader.resume(task, onProgress: _onProgress);
      await _load();
    } catch (error) {
      if (mounted) setState(() => _progress = 'Resume failed: $error');
      await _load();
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
    final t = tokens(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('My Uploads')),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.all(t.spacingMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _progress.isEmpty
                        ? 'Uploads stay private until approved.'
                        : _progress,
                    style: AppTextStyles.metadata(context),
                  ),
                  if (_progressFraction != null) ...[
                    SizedBox(height: t.spacingSm),
                    LinearProgressIndicator(value: _progressFraction),
                  ],
                  SizedBox(height: t.spacingSm),
                  AppSegmentedControl<int>(
                    values: const [0, 1],
                    labels: const ['Uploads', 'Submissions'],
                    selected: _tab,
                    onChanged: (index) {
                      setState(() => _tab = index);
                      _load();
                    },
                  ),
                ],
              ),
            ),
            if (_tab == 0)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
                child: AppPrimaryButton(
                  label: 'Upload file',
                  icon: CupertinoIcons.cloud_upload,
                  onPressed: _startUpload,
                ),
              ),
            if (_tab == 0 && _tasks.isNotEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSectionHeader(title: 'In progress on this device'),
                    for (final task in _tasks)
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.filename,
                              style: AppTextStyles.section(context),
                            ),
                            Text(
                              '${task.status} · ${task.completedParts.length}/${task.totalParts} parts',
                              style: AppTextStyles.metadata(context),
                            ),
                            Row(
                              children: [
                                TextButton(
                                  onPressed: () => _resume(task),
                                  child: const Text('Resume'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    _uploader.pause();
                                    setState(() => _progress = 'Paused.');
                                  },
                                  child: const Text('Pause'),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await _uploader.cancel(task);
                                    await _load();
                                  },
                                  child: const Text('Cancel'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: _status == 'loading'
                  ? const Center(child: CircularProgressIndicator.adaptive())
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
                        final isAwaiting =
                            state == 'awaiting_submission' ||
                            state == 'awaiting_details';
                        return AppListRow(
                          title:
                              item['original_filename']?.toString() ??
                              item['title']?.toString() ??
                              item['id']?.toString() ??
                              'Item',
                          subtitle: '$state${private ? ' · private' : ''}',
                          trailing: _tab == 1 && isAwaiting
                              ? TextButton(
                                  onPressed: () async {
                                    await ref
                                        .read(apiClientProvider)
                                        .submitSubmission(
                                          item['id'].toString(),
                                        );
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
      ),
    );
  }
}
