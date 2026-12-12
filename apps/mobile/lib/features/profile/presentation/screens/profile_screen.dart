import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  Map<String, dynamic>? _user;
  String _status = 'loading';
  String _error = '';

  @override
  void initState() {
    super.initState();
    final cached = ref.read(tabPrefetchProvider).data;
    if (cached.loaded && cached.me != null) {
      setState(() {
        _user = cached.me;
        _status = 'success';
      });
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final user = await ref.read(apiClientProvider).me();
      if (mounted) {
        setState(() {
          _user = user;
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

  Future<void> _signOut() async {
    try {
      await ref.read(apiClientProvider).logout();
    } catch (_) {}
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_status == 'loading')
            const Center(child: CircularProgressIndicator()),
          if (_status == 'error')
            Text('Error: $_error', style: const TextStyle(color: Colors.red)),
          if (_user != null) ...[
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(_user!['name']?.toString() ?? 'User'),
              subtitle: Text(_user!['email']?.toString() ?? ''),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: const Text('My Uploads'),
              subtitle: const Text(
                'Drafts, processing, pending review, approved',
              ),
              onTap: () => context.push('/uploads'),
            ),
            ListTile(
              leading: const Icon(Icons.favorite_outline),
              title: const Text('My Activity'),
              subtitle: const Text(
                'Playlists, likes, downloads, history, follows',
              ),
              onTap: () => context.go('/library'),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Preferences & Settings'),
              subtitle: const Text('Data saver, downloads, playback'),
              onTap: () => context.push('/settings'),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: _signOut,
            ),
          ] else if (_status == 'success') ...[
            const Text('Not signed in.'),
            FilledButton(onPressed: _load, child: const Text('Retry')),
          ],
        ],
      ),
    );
  }
}
