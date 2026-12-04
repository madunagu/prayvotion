import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_providers.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<dynamic> _results = const [];
  String _status = 'idle';
  String _error = '';
  String _scope = 'all';

  @override
  void initState() {
    super.initState();
    _controller.text = 'Sample';
    _search('Sample');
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
          _status = 'error';
          _error = '$error';
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Songs, lyrics, ministers, events',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: ['all', 'media', 'lyrics']
                .map(
                  (scope) => FilterChip(
                    label: Text(scope),
                    selected: _scope == scope,
                    onSelected: (_) {
                      setState(() => _scope = scope);
                      _search(_controller.text.trim());
                    },
                  ),
                )
                .toList(),
          ),
          Expanded(
            child: _status == 'loading'
                ? const Center(child: CircularProgressIndicator())
                : _status == 'error'
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Error: $_error',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  )
                : _results.isEmpty
                ? const Center(child: Text('No results. Try another query.'))
                : ListView.builder(
                    itemCount: _results.length,
                    itemBuilder: (context, index) {
                      final item = _results[index] as Map;
                      final start = item['start_ms'];
                      return ListTile(
                        title: Text(item['title']?.toString() ?? 'Untitled'),
                        subtitle: Text(
                          '${item['type']} · match: ${item['match_type']}'
                          '${start != null ? ' · ${Duration(milliseconds: (start as num).toInt())}' : ''}',
                        ),
                        onTap: () {
                          final id = item['media_id']?.toString();
                          if (id != null) {
                            final t = start != null ? '?t=$start' : '';
                            context.push('/media/$id$t');
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
