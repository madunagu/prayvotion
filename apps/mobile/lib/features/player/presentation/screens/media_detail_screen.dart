import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/playback/playback_actions.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../comments/presentation/category_chips.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../../ministers/domain/minister_profile.dart';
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

  String _durationLabel() {
    final ms =
        (_playback?['duration_ms'] as num?)?.toInt() ??
        (_media?['duration_ms'] as num?)?.toInt() ??
        0;
    if (ms <= 0) return '';
    final d = Duration(milliseconds: ms);
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final media = _media;
    final playback = _playback;
    final accent = widget.accentColor ?? AppAccents.forId(widget.id);
    final imageUrl =
        (media?['thumbnail_url'] ??
                media?['artwork_url'] ??
                media?['image_url'] ??
                '')
            .toString();
    final title = media?['title']?.toString() ?? 'Untitled';
    final description = (media?['description'] ?? '').toString();
    final mediaType = (media?['media_type'] ?? '').toString();
    final artists = HierarchyPerson.parseList(media?['artists']);
    final artistNames = artists
        .map((a) => a.name)
        .where((n) => n.isNotEmpty)
        .join(', ');
    final hasVideo =
        ((playback?['video_renditions'] as List?) ?? const []).isNotEmpty;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: _status == 'loading'
          ? const Center(child: CircularProgressIndicator.adaptive())
          : _status == 'error'
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Could not load this media.',
                      style: AppTextStyles.body(context),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _error,
                      style: AppTextStyles.metadata(context),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    TextButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : CustomScrollView(
              slivers: [
                SliverAppBar(
                  expandedHeight: 320,
                  pinned: true,
                  stretch: true,
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  leading: IconButton(
                    icon: const Icon(CupertinoIcons.back),
                    onPressed: () => context.pop(),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (imageUrl.isNotEmpty)
                          AppNetworkImage(
                            url: imageUrl,
                            fit: BoxFit.cover,
                            fallbackIcon: CupertinoIcons.music_note,
                          )
                        else
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  accent,
                                  Color.lerp(accent, Colors.black, 0.45)!,
                                ],
                              ),
                            ),
                            child: const Icon(
                              CupertinoIcons.music_note_2,
                              size: 96,
                              color: Colors.white54,
                            ),
                          ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x22000000),
                                Color(0x00000000),
                                Color(0xCC000000),
                              ],
                              stops: [0.0, 0.45, 1.0],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 24,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (mediaType.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    mediaType.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                  fontFamily: 'Montserrat',
                                ),
                              ),
                              if (artistNames.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  artistNames,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xE6FFFFFF),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: playback == null
                                    ? null
                                    : () async {
                                        await playMedia(
                                          context,
                                          ref,
                                          media!,
                                          initialPositionMs:
                                              widget.initialPositionMs,
                                        );
                                      },
                                icon: const Icon(CupertinoIcons.play_fill),
                                label: Text(
                                  widget.initialPositionMs != null
                                      ? 'Play from ${Duration(milliseconds: widget.initialPositionMs!)}'
                                      : 'Play',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            _ActionIconButton(
                              icon: CupertinoIcons.music_note_list,
                              tooltip: 'Add to playlist',
                              onTap: () => showCupertinoModalPopup(
                                context: context,
                                builder: (_) => AddToPlaylistSheet(
                                  mediaId: widget.id,
                                  title: title,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _ActionIconButton(
                              icon: CupertinoIcons.share,
                              tooltip: 'Share',
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Share link coming soon.'),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (_durationLabel().isNotEmpty)
                              _MetaChip(
                                icon: CupertinoIcons.time,
                                label: _durationLabel(),
                              ),
                            if (hasVideo)
                              const _MetaChip(
                                icon: CupertinoIcons.videocam,
                                label: 'Video available',
                              ),
                            if (playback?['package_version'] != null)
                              _MetaChip(
                                icon: CupertinoIcons.layers,
                                label: 'v${playback?['package_version']}',
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        EngagementBar(
                          type: 'media',
                          id: media?['id']?.toString() ?? widget.id,
                          initialLiked: media?['liked_by_me'] == true,
                          initialLikeCount:
                              (media?['like_count'] as num?)?.toInt() ?? 0,
                          initialViewCount:
                              (media?['view_count'] as num?)?.toInt() ?? 0,
                        ),
                        CategoryChips(
                          type: 'media',
                          id: media?['id']?.toString() ?? '',
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            'About',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(description, style: AppTextStyles.body(context)),
                        ],
                        if (artists.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            'People on this track',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          for (final person in artists)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: accent.withValues(alpha: 0.15),
                                child: Text(
                                  person.name.isNotEmpty
                                      ? person.name[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(person.name),
                              subtitle: person.label.isEmpty
                                  ? null
                                  : Text(person.label),
                              trailing: person.id.isEmpty
                                  ? null
                                  : const Icon(
                                      CupertinoIcons.chevron_right,
                                      size: 18,
                                    ),
                              onTap: person.id.isEmpty
                                  ? null
                                  : () =>
                                        context.push('/ministers/${person.id}'),
                            ),
                        ],
                        const SizedBox(height: 16),
                        const Divider(),
                        CommentsList(
                          type: 'media',
                          id: media?['id']?.toString() ?? widget.id,
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ActionIconButton extends StatelessWidget {
  const _ActionIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
