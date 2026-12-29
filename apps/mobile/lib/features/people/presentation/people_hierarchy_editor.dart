import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_providers.dart';
import '../../../core/widgets/app_widgets.dart';

/// One ordered, labelled person in an editable hierarchy list.
///
/// Serialises straight into the draft `entities` payload understood by
/// `UpdateSubmissionRequest` (`entity_type`/`entity_id`/`suggested_name`
/// plus optional `role`, `role_label`, `display_order`).
class HierarchyEntry {
  HierarchyEntry({
    required this.name,
    this.artistId,
    this.role,
    this.roleLabel,
    this.entityType = 'artists',
    this.suggested = false,
  });

  /// Catalogue id when matched/created; null for unlinked suggestions.
  final String? artistId;
  final String name;
  final String entityType;

  /// True when this came from a machine suggestion with no catalogue match.
  final bool suggested;

  String? role;
  String? roleLabel;

  String get label {
    final value = (roleLabel ?? '').trim();
    return value.isNotEmpty ? value : (role ?? '').trim();
  }

  Map<String, dynamic> toEntityJson(int displayOrder) => {
    'entity_type': entityType,
    'entity_id': artistId,
    'suggested_name': name,
    if ((role ?? '').trim().isNotEmpty) 'role': role!.trim(),
    if ((roleLabel ?? '').trim().isNotEmpty) 'role_label': roleLabel!.trim(),
    'display_order': displayOrder,
  };

  static HierarchyEntry? fromCandidate(Map<String, dynamic> candidate) {
    final type = candidate['entity_type']?.toString() ?? '';
    if (type != 'artists') return null; // editor is people-only for now
    final name =
        candidate['suggested_name']?.toString() ??
        candidate['name']?.toString() ??
        '';
    if (name.trim().isEmpty) return null;
    final id = candidate['entity_id']?.toString();
    return HierarchyEntry(
      name: name.trim(),
      artistId: (id != null && id.isNotEmpty) ? id : null,
      role: candidate['role']?.toString(),
      roleLabel: candidate['role_label']?.toString(),
      suggested: id == null || id.isEmpty,
    );
  }

  static HierarchyEntry fromCatalogue(Map<String, dynamic> artist) =>
      HierarchyEntry(
        name: (artist['name'] ?? 'Unnamed minister').toString(),
        artistId: artist['id']?.toString(),
      );
}

/// Single-page people hierarchy editor (Option 2):
///
/// - **Top:** search catalogue ministers; a "Create minister page" action
///   appears when the typed name has no match (regular uploaders without
///   `manage.catalogue` get a clear message and the name is kept as an
///   unlinked suggestion instead of silently failing).
/// - **Middle:** machine suggestions from processing, one tap to add.
/// - **Bottom:** the ordered list being built — drag to reorder (long-press
///   handle), tap to edit role/label in a bottom sheet, swipe/button to
///   remove. Duplicates are prevented by catalogue id (or exact name for
///   unlinked suggestions).
///
/// The editor owns its entries; callers read [entries] (in display order)
/// when saving. Initial entries come from confirmed draft candidates.
class PeopleHierarchyEditor extends ConsumerStatefulWidget {
  const PeopleHierarchyEditor({
    super.key,
    required this.initialEntries,
    required this.suggestions,
    required this.enabled,
    this.onChanged,
  });

  /// Already-confirmed people (draft candidates with status confirmed).
  final List<HierarchyEntry> initialEntries;

  /// Machine-suggested people (unlinked); tappable to add.
  final List<HierarchyEntry> suggestions;

  final bool enabled;
  final VoidCallback? onChanged;

  @override
  ConsumerState<PeopleHierarchyEditor> createState() =>
      _PeopleHierarchyEditorState();
}

class _PeopleHierarchyEditorState extends ConsumerState<PeopleHierarchyEditor> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<HierarchyEntry> _entries = [];
  List<Map<String, dynamic>> _results = const [];
  bool _searching = false;
  String _searchError = '';
  bool _creating = false;
  String _createError = '';

  @override
  void initState() {
    super.initState();
    _entries = [...widget.initialEntries];
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _contains(HierarchyEntry candidate) => _entries.any(
    (entry) =>
        (candidate.artistId != null && entry.artistId == candidate.artistId) ||
        entry.name.trim().toLowerCase() == candidate.name.trim().toLowerCase(),
  );

  void _notify() => widget.onChanged?.call();

  void _addEntry(HierarchyEntry entry) {
    if (_contains(entry)) return;
    setState(() => _entries = [..._entries, entry]);
    _notify();
  }

  void _removeEntry(int index) {
    setState(() => _entries = [..._entries]..removeAt(index));
    _notify();
  }

  void _onReorderItem(int oldIndex, int newIndex) {
    if (!widget.enabled) return;
    // onReorderItem already adjusts newIndex for the removed item.
    setState(() {
      final moved = [..._entries];
      final entry = moved.removeAt(oldIndex);
      moved.insert(newIndex.clamp(0, moved.length), entry);
      _entries = moved;
    });
    _notify();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final query = value.trim();
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
        _searchError = '';
        _createError = '';
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(query));
  }

  Future<void> _search(String query) async {
    try {
      final data = await ref
          .read(apiClientProvider)
          .catalogue('artists', q: query);
      if (!mounted) return;
      setState(() {
        _results = data
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
        _searching = false;
        _searchError = '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _searchError = '$error';
        _results = const [];
      });
    }
  }

  bool get _hasExactMatch {
    final query = _searchController.text.trim().toLowerCase();
    return _results.any(
      (artist) =>
          (artist['name']?.toString().trim().toLowerCase() ?? '') == query,
    );
  }

  Future<void> _createMinister() async {
    final name = _searchController.text.trim();
    if (name.length < 2) return;
    setState(() {
      _creating = true;
      _createError = '';
    });
    try {
      final created = await ref.read(apiClientProvider).createArtist(name);
      if (!mounted) return;
      _addEntry(HierarchyEntry.fromCatalogue(created));
      setState(() {
        _searchController.clear();
        _results = const [];
        _creating = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        // Regular uploaders cannot create catalogue pages; keep the name as
        // an unlinked suggestion so the draft still records the credit.
        _createError = error.status == 403 || error.status == 401
            ? 'Only catalogue editors can create minister pages. '
                  'Added "$name" as an unlinked suggestion instead.'
            : error.message;
      });
      if (error.status == 403 || error.status == 401) {
        _addEntry(HierarchyEntry(name: name, suggested: true));
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _creating = false;
        _createError = '$error';
      });
    }
  }

  Future<void> _editEntry(int index) async {
    final entry = _entries[index];
    final roleController = TextEditingController(text: entry.role ?? '');
    final labelController = TextEditingController(text: entry.roleLabel ?? '');
    final result = await showCupertinoModalPopup<bool>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(entry.name),
        message: const Text(
          'Role key is the stable machine value (e.g. lead_vocalist). '
          'Label is what listeners see (e.g. Lead Vocalist).',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                CupertinoTextField(
                  controller: roleController,
                  placeholder: 'Role key (e.g. lead_vocalist)',
                  enabled: widget.enabled,
                ),
                const SizedBox(height: 8),
                CupertinoTextField(
                  controller: labelController,
                  placeholder: 'Display label (e.g. Lead Vocalist)',
                  enabled: widget.enabled,
                ),
              ],
            ),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save role'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Remove from list'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    roleController.dispose();
    labelController.dispose();
    if (result == null || !mounted) return;
    if (!result) {
      _removeEntry(index);
      return;
    }
    setState(() {
      entry.role = roleController.text.trim().isEmpty
          ? null
          : roleController.text.trim();
      entry.roleLabel = labelController.text.trim().isEmpty
          ? null
          : labelController.text.trim();
    });
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final query = _searchController.text.trim();
    final suggestions = widget.suggestions.where((s) => !_contains(s)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // --- Search / create (top) ---
        CupertinoSearchTextField(
          controller: _searchController,
          placeholder: 'Find a minister, worship leader or singer',
          enabled: widget.enabled,
          onChanged: _onSearchChanged,
        ),
        if (_searching)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Center(child: CupertinoActivityIndicator()),
          ),
        if (_searchError.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(top: t.spacingSm),
            child: Text(_searchError, style: AppTextStyles.metadata(context)),
          ),
        if (query.length >= 2 && !_searching && _results.isEmpty)
          Padding(
            padding: EdgeInsets.only(top: t.spacingSm),
            child: Text(
              'No minister named “$query” yet.',
              style: AppTextStyles.metadata(context),
            ),
          ),
        for (final artist in _results)
          if (!_contains(HierarchyEntry.fromCatalogue(artist)))
            AppListRow(
              title: artist['name']?.toString() ?? 'Unnamed minister',
              subtitle: ((artist['aliases'] as List?) ?? const []).join(', '),
              leading: const Icon(CupertinoIcons.person_add_solid),
              trailing: const Icon(CupertinoIcons.add_circled_solid),
              onTap: widget.enabled
                  ? () => _addEntry(HierarchyEntry.fromCatalogue(artist))
                  : null,
            ),
        if (query.length >= 2 && !_hasExactMatch)
          Padding(
            padding: EdgeInsets.only(top: t.spacingSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CupertinoButton.filled(
                  onPressed: (widget.enabled && !_creating)
                      ? _createMinister
                      : null,
                  child: Text(
                    _creating
                        ? 'Creating…'
                        : 'Create minister page for “$query”',
                  ),
                ),
                if (_createError.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: t.spacingXs),
                    child: Text(
                      _createError,
                      style: AppTextStyles.metadata(context),
                    ),
                  ),
              ],
            ),
          ),
        // --- Machine suggestions ---
        if (suggestions.isNotEmpty) ...[
          AppSectionHeader(title: 'Suggested from processing'),
          for (final suggestion in suggestions)
            AppListRow(
              title: suggestion.name,
              subtitle: 'Tap to add as unlinked suggestion',
              leading: const Icon(CupertinoIcons.sparkles),
              trailing: const Icon(CupertinoIcons.add_circled),
              onTap: widget.enabled ? () => _addEntry(suggestion) : null,
            ),
        ],
        // --- Ordered hierarchy (bottom) ---
        AppSectionHeader(
          title: 'People on this track · ${_entries.length}',
          action: Text(
            'Drag to reorder',
            style: AppTextStyles.metadata(context),
          ),
        ),
        if (_entries.isEmpty)
          Text(
            'No people yet. Search above or add a suggestion — order and '
            'roles appear here as you build the list.',
            style: AppTextStyles.metadata(context),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _entries.length,
            itemBuilder: (context, index) {
              final entry = _entries[index];
              return AppCard(
                key: ValueKey('${entry.artistId ?? entry.name}-$index'),
                padding: EdgeInsets.symmetric(
                  horizontal: t.spacingSm,
                  vertical: t.spacingXs,
                ),
                child: Row(
                  children: [
                    Text('${index + 1}', style: AppTextStyles.section(context)),
                    SizedBox(width: t.spacingSm),
                    CircleAvatar(
                      child: Text(entry.name.isNotEmpty ? entry.name[0] : '?'),
                    ),
                    SizedBox(width: t.spacingSm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.name, style: AppTextStyles.body(context)),
                          Text(
                            [
                              if (entry.label.isNotEmpty) entry.label,
                              if (entry.suggested) 'unlinked suggestion',
                              if (entry.artistId != null) 'in catalogue',
                            ].join(' · '),
                            style: AppTextStyles.metadata(context),
                          ),
                        ],
                      ),
                    ),
                    if (widget.enabled) ...[
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => _editEntry(index),
                        child: const Icon(CupertinoIcons.pencil),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => _removeEntry(index),
                        child: const Icon(CupertinoIcons.minus_circle),
                      ),
                      const Icon(CupertinoIcons.line_horizontal_3),
                    ],
                  ],
                ),
              );
            },
            onReorder: _onReorderItem,
          ),
      ],
    );
  }

  /// Entries in display order (callers serialise on save).
  List<HierarchyEntry> get entries => List.unmodifiable(_entries);
}

/// Shows the hierarchy editor as a modal bottom sheet and resolves with the
/// edited entries (in display order), or null when cancelled.
Future<List<HierarchyEntry>?> showHierarchyEditorSheet(
  BuildContext context, {
  required List<HierarchyEntry> initialEntries,
  required List<HierarchyEntry> suggestions,
  required bool enabled,
}) async {
  final editorKey = GlobalKey<_PeopleHierarchyEditorState>();
  final confirmed = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: const Text('People on this track'),
      actions: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: PeopleHierarchyEditor(
              key: editorKey,
              initialEntries: initialEntries,
              suggestions: suggestions,
              enabled: enabled,
            ),
          ),
        ),
        CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Done'),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
    ),
  );
  if (confirmed != true) return null;
  return editorKey.currentState?.entries;
}
