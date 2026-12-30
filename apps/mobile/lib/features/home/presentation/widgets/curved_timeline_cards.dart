import 'package:flutter/material.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/util/relative_time.dart';
import '../../../../core/widgets/avatar_stack.dart';
import '../../../../core/widgets/curved_feed_card.dart';
import '../../domain/timeline_item.dart';

Color _onColor(Color color) =>
    color.computeLuminance() > 0.45 ? Colors.black87 : Colors.white;

/// Event card lifted from the reference design: relative time, large title,
/// attendee avatar stack + “Join … and N others”, ghost calendar icon, and the
/// reverse-stack overlap (see [CurvedFeedCard]).
class CurvedEventCard extends StatelessWidget {
  const CurvedEventCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
    this.overlap = 40,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    final foreground = _onColor(color);
    final startsAt = item.payload['starts_at'] == null
        ? item.publishedAt
        : DateTime.tryParse(item.payload['starts_at'].toString());
    final attendees = ((item.payload['attendees'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => (e['name'] ?? '').toString())
        .where((name) => name.isNotEmpty)
        .toList();
    final attendeeCount =
        (item.payload['attendee_count'] as num?)?.toInt() ?? attendees.length;

    return CurvedFeedCard(
      color: color,
      isFirst: isFirst,
      height: 280,
      overlap: overlap,
      onTap: onTap,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 12),
              Text(
                relativeTimeLabel(startsAt),
                style: AppTextStyles.metadata(
                  context,
                ).copyWith(color: foreground.withValues(alpha: 0.75)),
              ),
              Text(
                item.title,
                maxLines: 2,

                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  AvatarStack(names: attendees, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      attendees.isEmpty
                          ? (attendeeCount > 0
                                ? 'Join $attendeeCount others'
                                : '…Be the first to join')
                          : 'Join ${attendees.take(2).join(', ')} and $attendeeCount others',
                      style: AppTextStyles.metadata(context).copyWith(
                        color: foreground,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
          Positioned(
            right: 40,
            bottom: 50,
            child: Icon(
              Icons.event_outlined,
              size: 70,
              color: foreground.withValues(alpha: 0.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Video card lifted from the reference design: animated GIF cover background,
/// relative time + duration row, title, centred gradient play button, and the
/// artist avatar stack + “By …” line. Falls back to the solid accent colour
/// with a ghost videocam icon when no preview GIF/thumbnail exists yet.
class CurvedVideoCard extends StatelessWidget {
  const CurvedVideoCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
    this.overlap = 40,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;
  final double overlap;

  List<String> get _artists {
    final artists = item.payload['artists'] as List? ?? const [];
    return artists
        .map((a) => (a is Map ? a['name'] : a)?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
  }

  Duration? get _duration {
    final ms = (item.payload['duration_ms'] as num?)?.toInt();
    return ms == null ? null : Duration(milliseconds: ms);
  }

  String get _backgroundUrl {
    final gif = item.payload['preview_gif_url']?.toString() ?? '';
    if (gif.isNotEmpty) return gif;
    final thumbnail = item.payload['thumbnail_url']?.toString() ?? '';
    if (thumbnail.isNotEmpty) return thumbnail;
    return item.imageUrl ?? '';
  }

  String get _byline {
    if (_artists.isEmpty) return '';
    final shown = _artists.take(2).join(', ');
    return 'By $shown${_artists.length > 2 ? ' and others' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _onColor(color);
    final backgroundUrl = _backgroundUrl;
    final hasImage = backgroundUrl.isNotEmpty;
    final textColor = hasImage ? Colors.white : foreground;

    return CurvedFeedCard(
      color: color,
      isFirst: isFirst,
      height: 320,
      overlap: overlap,
      backgroundImageUrl: hasImage ? backgroundUrl : null,
      onTap: onTap,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(right: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      relativeTimeLabel(item.publishedAt),
                      style: AppTextStyles.metadata(
                        context,
                      ).copyWith(color: textColor.withValues(alpha: 0.85)),
                    ),
                    Text(
                      durationLabel(_duration),
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Center(
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFD96F9F), Color(0xFF4666E5)],
                    ),
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  AvatarStack(names: _artists.take(7).toList(), size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _byline,
                      style: AppTextStyles.metadata(context).copyWith(
                        color: textColor.withValues(alpha: 0.9),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
            ],
          ),
          if (!hasImage)
            Positioned(
              right: 40,
              bottom: 50,
              child: Icon(
                Icons.videocam_outlined,
                size: 70,
                color: foreground.withValues(alpha: 0.2),
              ),
            ),
        ],
      ),
    );
  }
}

/// Music card lifted from the reference design: relative time + duration row,
/// large title, artist avatar/name, circular artwork (or ghost headphones).
class CurvedMusicCard extends StatelessWidget {
  const CurvedMusicCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
    this.overlap = 40,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;
  final double overlap;

  String get _artist {
    final artists = item.payload['artists'] as List? ?? const [];
    if (artists.isEmpty) return 'Unknown artist';
    final first = artists.first;
    return (first is Map ? first['name'] : first)?.toString() ??
        'Unknown artist';
  }

  Duration? get _duration {
    final ms = (item.payload['duration_ms'] as num?)?.toInt();
    return ms == null ? null : Duration(milliseconds: ms);
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _onColor(color);

    return CurvedFeedCard(
      color: color,
      isFirst: isFirst,
      height: 280,
      overlap: overlap,
      onTap: onTap,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    relativeTimeLabel(item.publishedAt),
                    style: AppTextStyles.metadata(
                      context,
                    ).copyWith(color: foreground.withValues(alpha: 0.75)),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: Text(
                      durationLabel(_duration),
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  AvatarBadge(name: _artist, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _artist,
                      style: AppTextStyles.metadata(context).copyWith(
                        color: foreground,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
          Positioned(
            right: 40,
            bottom: 50,
            child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(60),
                    child: Image.network(
                      item.imageUrl!,
                      width: 70,
                      height: 70,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) => Icon(
                        Icons.headphones_outlined,
                        size: 70,
                        color: foreground.withValues(alpha: 0.2),
                      ),
                    ),
                  )
                : Icon(
                    Icons.headphones_outlined,
                    size: 70,
                    color: foreground.withValues(alpha: 0.2),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Post card: 280pt curved card with title, poster name, and a featured image
/// preview (rounded, cover-fit) like other feed cards.
class CurvedPostCard extends StatelessWidget {
  const CurvedPostCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
    this.overlap = 40,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;
  final double overlap;

  String get _poster {
    final p = item.payload;
    final name = (p['author_name'] ?? p['author'] ?? p['owner_name'] ?? p['poster_name'] ?? '').toString();
    if (name.isNotEmpty) return name;
    final author = p['author'];
    if (author is Map) return (author['name'] ?? '').toString();
    return 'Post';
  }

  String get _imageUrl {
    final direct = item.imageUrl ?? '';
    if (direct.isNotEmpty) return direct;
    final p = item.payload;
    final img = (p['image_url'] ?? p['cover_image_url'] ?? p['thumbnail_url'] ?? '').toString();
    if (img.isNotEmpty) return img;
    final images = p['images'];
    if (images is List && images.isNotEmpty) {
      final first = images.first;
      if (first is Map) return (first['url'] ?? first['image_url'] ?? '').toString();
      return first.toString();
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _onColor(color);
    final imageUrl = _imageUrl;
    final poster = _poster;

    return CurvedFeedCard(
      color: color,
      isFirst: isFirst,
      height: 280,
      overlap: overlap,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(
            relativeTimeLabel(item.publishedAt),
            style: AppTextStyles.metadata(context)
                .copyWith(color: foreground.withValues(alpha: 0.75)),
          ),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            poster,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.metadata(context).copyWith(
              color: foreground.withValues(alpha: 0.85),
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 24, bottom: 20),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: foreground.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (context, error, stack) => Container(
                          color: foreground.withValues(alpha: 0.12),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.article_outlined,
                            color: foreground.withValues(alpha: 0.35),
                            size: 36,
                          ),
                        ),
                      )
                    : Container(
                        color: foreground.withValues(alpha: 0.12),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.article_outlined,
                          color: foreground.withValues(alpha: 0.35),
                          size: 36,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Devotional card: 280pt curved card matching the feed deck style.
class CurvedDevotionalCard extends StatelessWidget {
  const CurvedDevotionalCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
    this.overlap = 40,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;
  final double overlap;

  String get _poster {
    final p = item.payload;
    final name = (p['author_name'] ?? p['author'] ?? p['owner_name'] ?? '').toString();
    if (name.isNotEmpty) return name;
    final author = p['author'];
    if (author is Map) return (author['name'] ?? '').toString();
    return 'Devotional';
  }

  String get _imageUrl {
    final direct = item.imageUrl ?? '';
    if (direct.isNotEmpty) return direct;
    final p = item.payload;
    return (p['image_url'] ?? p['cover_image_url'] ?? p['thumbnail_url'] ?? '').toString();
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _onColor(color);
    final imageUrl = _imageUrl;
    final subtitle = (item.excerpt ?? item.payload['summary'] ?? '').toString();

    return CurvedFeedCard(
      color: color,
      isFirst: isFirst,
      height: 280,
      overlap: overlap,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(
            relativeTimeLabel(item.publishedAt),
            style: AppTextStyles.metadata(context)
                .copyWith(color: foreground.withValues(alpha: 0.75)),
          ),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle.isNotEmpty ? subtitle : _poster,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.metadata(context).copyWith(
              color: foreground.withValues(alpha: 0.85),
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 24, bottom: 20),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: foreground.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUrl.isNotEmpty
                    ? Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (context, error, stack) => Container(
                          color: foreground.withValues(alpha: 0.12),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.menu_book_outlined,
                            color: foreground.withValues(alpha: 0.35),
                            size: 36,
                          ),
                        ),
                      )
                    : Container(
                        color: foreground.withValues(alpha: 0.12),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.menu_book_outlined,
                          color: foreground.withValues(alpha: 0.35),
                          size: 36,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
