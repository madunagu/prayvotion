import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../people/presentation/people_hierarchy_editor.dart';

/// Editable submission draft (plan §5.8). Extracted/machine values arrive as
/// suggestions; only values the uploader confirms are sent back, and the
/// client can never set approval or publication state. Saving moves the
/// draft to `ready_for_submission`; submitting then requires a confirmed
/// title and rights declaration (server-enforced).
class SubmissionEditorScreen extends ConsumerStatefulWidget {
  const SubmissionEditorScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<SubmissionEditorScreen> createState() =>
      _SubmissionEditorScreenState();
}

const _editableStates = {
  'draft',
  'awaiting_details',
  'ready_for_submission',
  'needs_revision',
};

class _SubmissionEditorScreenState
    extends ConsumerState<SubmissionEditorScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _language = TextEditingController();
  final _rightsType = TextEditingController(text: 'original_or_licensed');

  Map<String, dynamic>? _submission;
  List<HierarchyEntry> _entries = const [];
  List<HierarchyEntry> _suggestions = const [];
  Map<String, dynamic>? _cascade;
  bool _rightsConfirmed = false;
  String _status = 'loading';
  String _error = '';
  String _message = '';
  bool _busy = false;

  String get _editorialStatus =>
      _submission?['editorial_status']?.toString() ?? '';
  bool get _editable => _editableStates.contains(_editorialStatus);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _language.dispose();
    _rightsType.dispose();
    super.dispose();
  }

  String _prefill(Map<String, dynamic> source, String key) {
    final confirmed = source['user_confirmed'];
    if (confirmed is Map && confirmed[key] != null) {
      return confirmed[key].toString();
    }
    final extracted = source['extracted'];
    if (extracted is Map && extracted[key] != null) {
      return extracted[key].toString();
    }
    final suggestions = source['machine_suggestions'];
    if (suggestions is Map && suggestions[key] != null) {
      return suggestions[key].toString();
    }
    return '';
  }

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
      _message = '';
    });
    try {
      final submission = await ref
          .read(apiClientProvider)
          .submission(widget.id);
      final metadata =
          (submission['metadata'] as Map?)?.cast<String, dynamic>() ?? const {};
      if (mounted) {
        setState(() {
          _submission = submission;
          _title.text = _prefill(metadata, 'title');
          _description.text = _prefill(metadata, 'description');
          _language.text = _prefill(metadata, 'language');
          final rights =
              (submission['rights'] as Map?)?.cast<String, dynamic>() ??
              const {};
          _rightsConfirmed = rights['confirmed'] as bool? ?? false;
          if (rights['type'] != null) {
            _rightsType.text = rights['type'].toString();
          }
          final candidates =
              ((submission['entity_candidates'] as List?) ?? const [])
                  .whereType<Map>()
                  .map((e) => e.cast<String, dynamic>())
                  .toList();
          _entries = [
            for (final candidate in candidates)
              if (candidate['status'] == 'confirmed')
                ?HierarchyEntry.fromCandidate(candidate),
          ];
          _suggestions = [
            for (final candidate in candidates)
              if (candidate['status'] != 'confirmed')
                ?HierarchyEntry.fromCandidate(candidate),
          ];
          _status = 'success';
        });
        _loadCascade(submission['media_id']?.toString());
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

  Future<void> _loadCascade(String? mediaId) async {
    if (mediaId == null || mediaId.isEmpty) return;
    try {
      final cascade = await ref.read(apiClientProvider).mediaCascade(mediaId);
      if (mounted) setState(() => _cascade = cascade);
    } catch (_) {
      // Cascade is supplementary detail; the draft itself still loads.
    }
  }

  Future<void> _openHierarchyEditor() async {
    final edited = await showHierarchyEditorSheet(
      context,
      initialEntries: _entries,
      suggestions: _suggestions,
      enabled: _editable,
    );
    if (edited == null || !mounted) return;
    setState(() {
      _entries = edited;
      _message = 'People updated. Save the draft to keep them.';
    });
  }

  Future<void> _saveDraft() async {
    setState(() {
      _busy = true;
      _message = '';
    });
    final api = ref.read(apiClientProvider);
    try {
      final entities = [
        for (var i = 0; i < _entries.length; i++) _entries[i].toEntityJson(i),
      ];
      final updated = await api.updateSubmission(widget.id, {
        'confirmed': {
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'language': _language.text.trim(),
        },
        'entities': entities,
        'rights_confirmed': _rightsConfirmed,
        'rights_type': _rightsType.text.trim(),
      });
      if (mounted) {
        setState(() {
          _submission = updated;
          _busy = false;
          _message = 'Draft saved. You can now submit it for review.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = '$error';
        });
      }
    }
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await ref.read(apiClientProvider).submitSubmission(widget.id);
      if (mounted) {
        setState(() {
          _busy = false;
          _message = 'Submitted for review. It stays private until approved.';
        });
        await _load();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = '$error';
        });
      }
    }
  }

  Future<void> _withdraw() async {
    try {
      await ref.read(apiClientProvider).withdrawSubmission(widget.id);
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) setState(() => _message = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final submission = _submission;
    final rejection = submission?['rejection_reason']?.toString() ?? '';
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Edit submission'),
      ),
      child: SafeArea(
        child: _status == 'loading'
            ? const Center(child: CupertinoActivityIndicator())
            : _status == 'error'
            ? AppAsyncState(status: 'error', error: _error, onRetry: _load)
            : ListView(
                padding: EdgeInsets.all(t.spacingMd),
                children: [
                  Text(
                    'Status: ${_editorialStatus.replaceAll('_', ' ')}'
                    '${submission?['version_number'] != null ? ' · v${submission!['version_number']}' : ''}'
                    '${submission?['is_publicly_visible'] == true ? ' · public' : ' · private'}',
                    style: AppTextStyles.metadata(context),
                  ),
                  if (rejection.isNotEmpty) ...[
                    SizedBox(height: t.spacingSm),
                    AppCard(
                      child: Text(
                        'Reviewer note: $rejection',
                        style: AppTextStyles.body(context),
                      ),
                    ),
                  ],
                  if (!_editable) ...[
                    SizedBox(height: t.spacingSm),
                    Text(
                      'This submission is no longer editable in its current state.',
                      style: AppTextStyles.metadata(context),
                    ),
                  ],
                  SizedBox(height: t.spacingMd),
                  _field('Title', _title, 'Song or sermon title'),
                  SizedBox(height: t.spacingSm),
                  _field(
                    'Description',
                    _description,
                    'What is this recording?',
                    maxLines: 4,
                  ),
                  SizedBox(height: t.spacingSm),
                  _field('Language', _language, 'e.g. en, yo, ig'),
                  AppSectionHeader(title: 'People on this track'),
                  Text(
                    'Search, create, order and label everyone credited on this '
                    'recording. Confirmed people are applied when an admin '
                    'approves; unlinked suggestions are kept for reviewers.',
                    style: AppTextStyles.metadata(context),
                  ),
                  SizedBox(height: t.spacingSm),
                  if (_entries.isEmpty)
                    Text(
                      'No people confirmed yet.',
                      style: AppTextStyles.metadata(context),
                    )
                  else
                    for (var i = 0; i < _entries.length; i++)
                      AppListRow(
                        title:
                            '${i + 1}. ${_entries[i].name}'
                            '${_entries[i].label.isNotEmpty ? ' — ${_entries[i].label}' : ''}',
                        subtitle: _entries[i].suggested
                            ? 'unlinked suggestion'
                            : 'in catalogue',
                        leading: CircleAvatar(
                          child: Text(
                            _entries[i].name.isNotEmpty
                                ? _entries[i].name[0]
                                : '?',
                          ),
                        ),
                        onTap: _editable ? _openHierarchyEditor : null,
                      ),
                  if (_editable)
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _busy ? null : _openHierarchyEditor,
                      child: const Text('Add, order or label people'),
                    ),
                  if (_cascade != null) ...[
                    AppSectionHeader(title: 'Processing details'),
                    Text(
                      _cascadeSummary(_cascade!),
                      style: AppTextStyles.metadata(context),
                    ),
                  ],
                  AppSectionHeader(title: 'Rights'),
                  AppListRow(
                    title: 'I have the rights to publish this',
                    subtitle: 'Required before submission for review.',
                    trailing: CupertinoSwitch(
                      value: _rightsConfirmed,
                      onChanged: _editable
                          ? (value) => setState(() => _rightsConfirmed = value)
                          : null,
                    ),
                  ),
                  _field('Rights type', _rightsType, 'original_or_licensed'),
                  if (_message.isNotEmpty) ...[
                    SizedBox(height: t.spacingSm),
                    Text(_message, style: AppTextStyles.body(context)),
                  ],
                  SizedBox(height: t.spacingMd),
                  if (_editable) ...[
                    AppPrimaryButton(
                      label: 'Save draft',
                      icon: CupertinoIcons.check_mark_circled,
                      onPressed: _busy ? null : _saveDraft,
                    ),
                    SizedBox(height: t.spacingSm),
                    CupertinoButton.filled(
                      onPressed:
                          _busy || _editorialStatus != 'ready_for_submission'
                          ? null
                          : _submit,
                      child: const Text('Submit for review'),
                    ),
                    CupertinoButton(
                      onPressed: _withdraw,
                      child: const Text('Withdraw submission'),
                    ),
                  ] else if (_editorialStatus == 'pending_approval')
                    Text(
                      'Pending administrator review. You will be able to edit again if revisions are requested.',
                      style: AppTextStyles.metadata(context),
                    ),
                ],
              ),
      ),
    );
  }

  String _cascadeSummary(Map<String, dynamic> cascade) {
    final counts = (cascade['counts'] as Map?) ?? const {};
    final transcript = cascade['transcript'] as Map?;
    final submission = cascade['submission'] as Map?;
    final stages = ((cascade['stages'] as List?) ?? const [])
        .whereType<Map>()
        .map(
          (s) =>
              '${s['stage']}: ${s['state']}'
              '${s['error_detail'] != null ? ' (${s['error_detail']})' : ''}',
        )
        .join(' · ');
    final lines = <String>[
      'Media: ${cascade['media_type'] ?? ''}'
          '${cascade['duration_ms'] != null ? ' · ${cascade['duration_ms']} ms' : ''}'
          ' · ${cascade['publication_status'] ?? ''}',
      'Variants: ${counts['audio_renditions'] ?? 0} audio · '
          '${counts['video_renditions'] ?? 0} video · '
          '${counts['manifests'] ?? 0} manifests · '
          '${counts['thumbnails'] ?? 0} thumbnails · '
          '${counts['preview_gifs'] ?? 0} preview GIFs',
      if (transcript != null)
        'Lyrics/transcript: v${transcript['version']} · '
            '${transcript['segments']} segments'
            '${transcript['machine_generated'] == true ? ' (machine)' : ''}'
      else
        'Lyrics/transcript: not generated yet',
      if (submission != null)
        'Draft: ${submission['editorial_status']} (v${submission['version_number']})',
      if (stages.isNotEmpty) 'Stages: $stages',
    ];
    return lines.join('\n');
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String placeholder, {
    int maxLines = 1,
  }) {
    final t = tokens(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.section(context)),
        SizedBox(height: t.spacingXs),
        CupertinoTextField(
          controller: controller,
          placeholder: placeholder,
          maxLines: maxLines,
          enabled: _editable,
        ),
      ],
    );
  }
}
