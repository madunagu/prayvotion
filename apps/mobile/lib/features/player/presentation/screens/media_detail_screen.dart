import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/playback/playback_actions.dart';
import '../../../ministers/domain/minister_profile.dart';

import '../../../../core/api/api_providers.dart';
import '../../../comments/presentation/category_chips.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../playlists/presentation/widgets/add_to_playlist_sheet.dart';

class MediaDetailScreen extends ConsumerStatefulWidget {
  const MediaDetailScreen({
    super.key,
    required this.id,
    this.initialPositionMs,
    this.accentColor,
  });
  final String id;
  final int? initialPositionMs;
  final Color? accentColor;

  @override
  ConsumerState<MediaDetailScreen> createState() => _MediaDetailScreenState();
}

class _MediaDetailScreenState extends ConsumerState<MediaDetailScreen> {
  Map<String, dynamic>? _media;
  Map<String, dynamic>? _playback;
  String _status = 'loading';
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ref.read(apiClientProvider);
    try {
      final media = await api.media(widget.id);
      final playback = await api.playback(widget.id);
      if (mounted) {
        setState(() {
          _media = media;
          _playback = playback;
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
  Widget build(BuildContext context) {
    final media = _media;
    final playback = _playback;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Media'),
        backgroundColor: widget.accentColor,
        foregroundColor: widget.accentColor == null ? null : Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: _status == 'loading'
            ? const Center(child: CircularProgressIndicator())
            : _status == 'error'
            ? Center(
                child: Text(
                  'Error: $_error',
                  style: const TextStyle(color: Colors.red),
                ),
              )
            : ListView(
                children: [
                  Text(
                    media?['title']?.toString() ?? 'Untitled',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Type: ${media?['media_type']} · Public: ${media?['is_public']}',
                  ),
                  if (((media?['artists'] as List?) ?? const [])
                      .isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text('People on this track'),
                    for (final person in HierarchyPerson.parseList(
                      media?['artists'],
                    ))
                      ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 16,
                          child: Text(
                            person.name.isNotEmpty ? person.name[0] : '?',
                          ),
                        ),
                        title: Text(person.name),
                        subtitle: person.label.isEmpty
                            ? null
                            : Text(person.label),
                        trailing: person.id.isEmpty
                            ? null
                            : const Icon(Icons.chevron_right),
                        onTap: person.id.isEmpty
                            ? null
                            : () => context.push('/ministers/${person.id}'),
                      ),
                  ],
                  EngagementBar(
                    type: 'media',
                    id: media?['id']?.toString() ?? widget.id,
                    initialLiked: media?['liked_by_me'] == true,
                    initialLikeCount:
                        (media?['like_count'] as num?)?.toInt() ?? 0,
                    initialViewCount:
                        (media?['view_count'] as num?)?.toInt() ?? 0,
                  ),
                  if (widget.initialPositionMs != null)
                    Text(
                      'Deep link seek: ${Duration(milliseconds: widget.initialPositionMs!)}',
                    ),
                  CategoryChips(
                    type: 'media',
                    id: media?['id']?.toString() ?? '',
                  ),
                  const Divider(),
                  if (playback == null)
                    const Text('No playback package available yet.')
                  else ...[
                    Text(
                      'Modes: ${(playback['available_modes'] as List?)?.join(', ') ?? '—'}',
                    ),
                    Text(
                      'Duration: ${Duration(milliseconds: (playback['duration_ms'] as num?)?.toInt() ?? 0)}',
                    ),
                    Text('Package v${playback['package_version']}'),
                    Text(
                      'Audio renditions: ${(playback['audio_renditions'] as List?)?.length ?? 0}',
                    ),
                    Text(
                      'Video renditions: ${(playback['video_renditions'] as List?)?.length ?? 0}',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: AppPrimaryButton(
                            label: 'Add to playlist',
                            icon: CupertinoIcons.add,
                            onPressed: () => showCupertinoModalPopup(
                              context: context,
                              builder: (_) => AddToPlaylistSheet(
                                mediaId: widget.id,
                                title: media?['title']?.toString(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppPrimaryButton(
                      label: widget.initialPositionMs != null
                          ? 'Play from ${Duration(milliseconds: widget.initialPositionMs!)}'
                          : 'Play',
                      icon: CupertinoIcons.play_fill,
                      onPressed: () async {
                        // playMedia binds the descriptor and seeks to the
                        // deep-link timestamp before playing.
                        await playMedia(
                          context,
                          ref,
                          media!,
                          initialPositionMs: widget.initialPositionMs,
                        );
                      },
                    ),
                  ],
                  const Divider(height: 32),
                  CommentsList(
                    type: 'media',
                    id: media?['id']?.toString() ?? '',
                  ),
                ],
              ),
      ),
    );
  }
}
