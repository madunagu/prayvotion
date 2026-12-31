import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/main_app_bar.dart';
import '../../../../core/playback/playback_actions.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  List<dynamic> _results = const [];
  String _status = 'idle';
  String _error = '';
  String _scope = 'all';
  List<dynamic> _suggestions = const [];
  static const _scopes = ['all', 'media', 'lyrics'];
  static const _scopeLabels = ['All', 'Songs', 'Lyrics'];

  @override
  void initState() {
    super.initState();
    _suggestions = ref.read(tabPrefetchProvider).data.categories;
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _search(query.trim()),
    );
  }

  Future<void> _search(String query) async {
    if (query.length < 2) {
      setState(() {
        _results = const [];
        _status = 'idle';
      });
      return;
    }
    setState(() {
      _status = 'loading';
      _error = '';
    });
    try {
      final results = await ref
          .read(apiClientProvider)
          .search(query, scope: _scope);
      if (mounted) {
        setState(() {
          _results = results;
          _status = 'success';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = error.toString().contains('Cannot reach')
              ? 'offline'
              : 'error';
          _error = '$error';
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final theme = Theme.of(context);
    final scopeIndex = _scopes.indexOf(_scope).clamp(0, _scopes.length - 1);
    return CustomScrollView(
      slivers: [
        MainSliverAppBar(
          title: 'Search',
          titleWidget: TextField(
            controller: _controller,
            focusNode: _focusNode,
            onChanged: _onChanged,
            onSubmitted: (value) => _search(value.trim()),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Search',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              filled: false,
            ),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1.15,
              letterSpacing: -0.42,
              fontFamily: 'Montserrat',
              color: theme.colorScheme.onSurface,
            ),
          ),
          trailing: IconButton(
            tooltip: 'Search',
            onPressed: () {
              if (_focusNode.hasFocus) {
                _search(_controller.text.trim());
              } else {
                _focusNode.requestFocus();
              }
            },
            icon: const Icon(Icons.search, size: 28, color: Color(0xFF757575)),
          ),
          tabs: _scopeLabels,
          selectedTabIndex: scopeIndex,
          onTabSelected: (index) {
            setState(() => _scope = _scopes[index]);
            _search(_controller.text.trim());
          },
        ),
        if (_suggestions.isNotEmpty && _controller.text.trim().isEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(t.spacingMd, t.spacingSm, t.spacingMd, 0),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: t.spacingSm,
                children: [
                  for (final raw in _suggestions.take(6))
                    ChoiceChip(
                      label: Text((raw is Map ? raw['name'] : raw).toString()),
                      selected: false,
                      onSelected: (_) {
                        final name = (raw is Map ? raw['name'] : raw)
                            .toString();
                        _controller.text = name;
                        _focusNode.requestFocus();
                        _search(name);
                      },
                    ),
                ],
              ),
            ),
          ),
        if (_status != 'success' || _results.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppAsyncState(
              status: _status,
              error: _error,
              onRetry: () => _search(_controller.text.trim()),
              emptyMessage: _controller.text.trim().length < 2
                  ? 'Search songs, lyrics, ministers, and events.'
                  : 'No results. Try a correction or different filter.',
            ),
          )
        else
          SliverList.builder(
            itemCount: _results.length,
            itemBuilder: (context, index) {
              final item = _results[index] as Map;
              final start = item['start_ms'];
              // Server hits carry the media id in `id` (no `media_id` key);
              // transcript hits seek via ?t= on open.
              final mediaId =
                  (item['id'] ?? item['media_id'])?.toString() ?? '';
              return AppListRow(
                title: item['title']?.toString() ?? 'Untitled',
                subtitle:
                    '${item['type']} · match: ${item['match_type']}'
                    '${start != null ? ' · ${Duration(milliseconds: (start as num).toInt())}' : ''}'
                    '${(item['excerpt']?.toString() ?? '').isNotEmpty ? ' · "${item['excerpt']}"' : ''}',
                leading: Icon(
                  item['type'] == 'transcript_segment'
                      ? CupertinoIcons.text_quote
                      : CupertinoIcons.music_note,
                ),
                heroTag: 'search-$mediaId',
                onTap: mediaId.isEmpty
                    ? null
                    : () async {
                        final startMs = start is num ? start.toInt() : null;
                        await playMedia(
                          context,
                          ref,
                          {'id': mediaId, 'title': item['title']?.toString() ?? 'Untitled'},
                          initialPositionMs: startMs,
                        );
                      },
              );
            },
          ),
      ],
    );
  }
}
