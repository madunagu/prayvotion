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
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;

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

/// Music card lifted from the reference design: relative time + duration row,
/// large title, artist avatar/name, circular artwork (or ghost headphones).
class CurvedMusicCard extends StatelessWidget {
  const CurvedMusicCard({
    super.key,
    required this.item,
    required this.color,
    required this.onTap,
    this.isFirst = false,
  });

  final TimelineItem item;
  final Color color;
  final VoidCallback onTap;
  final bool isFirst;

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
