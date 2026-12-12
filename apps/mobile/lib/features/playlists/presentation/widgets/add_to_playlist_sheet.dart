import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/design/design_system.dart';

/// Contextual action on any media (audio or video): add to an existing playlist
/// or create a new one. Never sets approval/publication state (plan §5.7/§5.8).
class AddToPlaylistSheet extends ConsumerStatefulWidget {
  const AddToPlaylistSheet({super.key, required this.mediaId, this.title});

  final String mediaId;
  final String? title;

  @override
  ConsumerState<AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends ConsumerState<AddToPlaylistSheet> {
  List<dynamic> _playlists = const [];
  bool _loading = true;
  String _message = '';
  final _newName = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).playlists();
      if (mounted) {
        setState(() {
          _playlists = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _add(String playlistId) async {
    try {
      await ref
          .read(apiClientProvider)
          .addPlaylistItem(playlistId, widget.mediaId);
      if (mounted) {
        setState(() => _message = 'Added to playlist.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = '$e');
      }
    }
  }

  Future<void> _createAndAdd() async {
    final name = _newName.text.trim();
    if (name.isEmpty) return;
    try {
      final api = ref.read(apiClientProvider);
      final created = await api.createPlaylist(name);
      await api.addPlaylistItem(
        created['id']?.toString() ?? '',
        widget.mediaId,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _message = '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(t.spacingMd),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSectionHeader(title: 'Add to playlist'),
              Text(
                widget.title ?? widget.mediaId,
                style: AppTextStyles.metadata(context),
              ),
              if (_message.isNotEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: t.spacingSm),
                  child: Text(
                    _message,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator.adaptive()),
                )
              else if (_playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('No playlists yet — create one below.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _playlists.length,
                    itemBuilder: (context, index) {
                      final playlist = _playlists[index] as Map;
                      return AppListRow(
                        title: playlist['title']?.toString() ?? 'Untitled',
                        subtitle: '${playlist['items']?.length ?? 0} tracks',
                        leading: const Icon(CupertinoIcons.music_note_list),
                        onTap: () => _add(playlist['id'].toString()),
                      );
                    },
                  ),
                ),
              const Divider(),
              CupertinoTextField(
                controller: _newName,
                placeholder: 'New playlist name',
              ),
              SizedBox(height: t.spacingSm),
              AppPrimaryButton(
                label: 'Create playlist and add',
                icon: CupertinoIcons.add,
                onPressed: _createAndAdd,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
