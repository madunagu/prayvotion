import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';

const _roles = ['All', 'Worship', 'Preaching', 'Prophetic'];

class MinistersScreen extends ConsumerStatefulWidget {
  const MinistersScreen({super.key});

  @override
  ConsumerState<MinistersScreen> createState() => _MinistersScreenState();
}

class _MinistersScreenState extends ConsumerState<MinistersScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _role = 'All';
  List<dynamic> _items = const [];
  String _status = 'idle';
  String _error = '';

  @override
  void initState() {
    super.initState();
    final cached = ref.read(tabPrefetchProvider).data;
    if (cached.loaded && cached.ministers.isNotEmpty) {
      setState(() {
        _items = cached.ministers;
        _status = 'success';
      });
    } else {
      _load();
    }
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
    });
    final q = _query.text.trim();
    final term = _role == 'All' ? q : (_role + (q.isEmpty ? '' : ' $q'));
    try {
      final data = await ref
          .read(apiClientProvider)
          .catalogue('artists', q: term);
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

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ministers')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _query,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Find a minister, worship leader or singer',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: _roles
                .map(
                  (role) => FilterChip(
                    label: Text(role),
                    selected: _role == role,
                    onSelected: (_) {
                      setState(() => _role = role);
                      _load();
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
                    child: Text(
                      'Error: $_error',
                      style: const TextStyle(color: Colors.red),
                    ),
                  )
                : _items.isEmpty
                ? const Center(
                    child: Text(
                      'No ministers found. Featured/popular groupings arrive with the catalogue.',
                    ),
                  )
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index] as Map;
                      return ListTile(
                        leading: CircleAvatar(
                          child: Text((item['name']?.toString() ?? '?')[0]),
                        ),
                        title: Text(item['name']?.toString() ?? 'Unnamed'),
                        subtitle: Text(
                          (item['aliases'] as List?)?.join(', ') ?? '',
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
