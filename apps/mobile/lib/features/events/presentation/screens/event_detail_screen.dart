import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/util/relative_time.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/avatar_stack.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../comments/presentation/category_chips.dart';
import '../../../comments/presentation/comments_list.dart';

/// Event detail. The layout lifts the reference EventScreen design (accent
/// sliver app bar with attendee strip, white sheet with image slider/host/
/// going pill, dark info section) onto this app's real APIs: event detail,
/// attendance join/leave, categories and comments. The app bar is tinted with
/// the same accent colour the feed card used, passed via router `extra`.
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.id, this.accentColor});
  final String id;
  final Color? accentColor;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

const _darkSection = Color(0xFF150428); // reference trendingColors[2]
const _mutedOnDark = Color(0xFF998FA2);
const _largeWhite = TextStyle(
  color: Colors.white,
  fontSize: 14,
  fontWeight: FontWeight.bold,
  letterSpacing: -0.14,
);
const _smallWhite = TextStyle(
  color: _mutedOnDark,
  fontSize: 12,
  fontWeight: FontWeight.w500,
  letterSpacing: -0.19,
);

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  Map<String, dynamic>? _event;
  String _status = 'loading';
  bool _attending = false;
  int _attendeeCount = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _status = 'loading');
    try {
      final data = await ref.read(apiClientProvider).event(widget.id);
      if (!mounted) return;
      setState(() {
        _event = data;
        _attending = data['attending'] == true;
        _attendeeCount =
            (data['attendee_count'] as num?)?.toInt() ??
            _namesOf(data['attendees']).length;
        _status = 'success';
      });
    } catch (_) {
      if (mounted && !silent) setState(() => _status = 'error');
    }
  }

  Future<void> _setAttending(bool going) async {
    if (_busy) return;
    final previousAttending = _attending;
    final previousCount = _attendeeCount;
    setState(() {
      _busy = true;
      _attending = going;
      _attendeeCount = (previousCount + (going ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      final api = ref.read(apiClientProvider);
      final result = going
          ? await api.joinEvent(widget.id)
          : await api.leaveEvent(widget.id);
      if (!mounted) return;
      setState(() {
        _attending = result['attending'] as bool? ?? going;
        _attendeeCount =
            (result['attendee_count'] as num?)?.toInt() ?? _attendeeCount;
        _busy = false;
      });
      await _load(silent: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _attending = previousAttending;
        _attendeeCount = previousCount;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update attendance. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor ?? AppAccents.forId(widget.id);
    final onAccent = accent.computeLuminance() > 0.45
        ? Colors.black87
        : Colors.white;

    if (_status == 'loading') {
      return Scaffold(
        backgroundColor: accent,
        body: Center(child: CircularProgressIndicator(color: onAccent)),
      );
    }
    if (_status == 'error' || _event == null) {
      return Scaffold(
        backgroundColor: _darkSection,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Could not load this event.',
                style: TextStyle(color: Colors.white70),
              ),
              TextButton(onPressed: () => _load(), child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final event = _event!;
    final name = (event['name'] ?? 'Event').toString();
    final description = (event['description'] ?? '').toString();
    final startsAt = _parseDate(event['starts_at']);
    final endsAt = _parseDate(event['ends_at']);
    final venue = event['venue'] is Map
        ? (event['venue'] as Map).cast<String, dynamic>()
        : null;
    final organisations = _mapsOf(event['organisations']);
    final artists = _mapsOf(event['artists']);
    final images = _stringsOf(event['images']);
    final attendees = _namesOf(event['attendees']);
    final hostName = organisations.isEmpty
        ? null
        : (organisations.first['name'] ?? '').toString();
    final hostDescription = organisations.isEmpty
        ? ''
        : (organisations.first['description'] ?? '').toString();

    return Scaffold(
      backgroundColor: _darkSection,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: accent,
            foregroundColor: onAccent,
            expandedHeight: 220,
            collapsedHeight: 100,
            floating: true,
            stretch: true,
            elevation: 4,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(80)),
            ),
            leading: BackButton(color: onAccent),
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.pin,
              expandedTitleScale: 1.2,
              titlePadding: const EdgeInsetsDirectional.only(
                start: 64,
                end: 24,
                bottom: 40,
              ),
              background: Container(
                padding: const EdgeInsets.only(right: 42),
                alignment: Alignment.centerRight,
                child: Icon(
                  Icons.calendar_today_outlined,
                  size: 70,
                  color: onAccent.withValues(alpha: 0.2),
                ),
              ),
              title: Text(
                name,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: onAccent,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.39,
                ),
              ),
            ),
            bottom: _AttendeesStrip(
              hostName: hostName,
              attendees: attendees,
              attendeeCount: _attendeeCount,
              attending: _attending,
              foreground: onAccent,
            ),
          ),
          // White sheet: image slider, host, going pill.
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(topRight: Radius.circular(80)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 35, vertical: 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (images.isNotEmpty) ...[
                    _ImageSlider(images: images),
                    const SizedBox(height: 21),
                  ],
                  if (hostName != null && hostName.isNotEmpty) ...[
                    Row(
                      children: [
                        AvatarBadge(name: hostName, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hostName,
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                hostDescription.isNotEmpty
                                    ? hostDescription
                                    : 'Host organisation',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                  ],
                  _AreYouGoing(
                    going: _attending,
                    busy: _busy,
                    onJoin: () => _setAttending(true),
                    onLeave: () => _setAttending(false),
                  ),
                  const SizedBox(height: 12),
                  EngagementBar(
                    type: 'event',
                    id: widget.id,
                    initialLiked: event['liked_by_me'] == true,
                    initialLikeCount:
                        (event['like_count'] as num?)?.toInt() ?? 0,
                    initialViewCount:
                        (event['view_count'] as num?)?.toInt() ?? 0,
                  ),
                ],
              ),
            ),
          ),
          // Dark info section: time, venue, organisations, featuring, host,
          // description, who's going.
          SliverToBoxAdapter(
            child: Container(
              color: _darkSection,
              padding: const EdgeInsets.only(left: 23, top: 20, right: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.access_time,
                        color: Color(0xFF757575),
                        size: 20,
                      ),
                      const SizedBox(width: 20),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            relativeTimeLabel(startsAt),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _timeRange(startsAt, endsAt),
                            style: const TextStyle(color: Color(0xFFB9AEC4)),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Single Occurrence Event',
                            style: _smallWhite,
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (venue != null) ...[
                    const SizedBox(height: 29),
                    _InfoRow(
                      icon: Icons.location_on_outlined,
                      title: (venue['name'] ?? '').toString(),
                      subtitle: (venue['address'] ?? '').toString(),
                    ),
                  ],
                  for (final organisation in organisations) ...[
                    const SizedBox(height: 14),
                    _InfoRow(
                      icon: Icons.groups_outlined,
                      title: (organisation['name'] ?? '').toString(),
                      subtitle: (organisation['description'] ?? '').toString(),
                    ),
                  ],
                  if (artists.isNotEmpty) ...[
                    const SizedBox(height: 29),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 24),
                      child: Text(
                        'Featuring',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    for (final artist in artists)
                      _InfoRow(
                        icon: Icons.music_note_outlined,
                        title: (artist['name'] ?? '').toString(),
                        subtitle:
                            (artist['role_label']?.toString() ??
                            artist['role']?.toString() ??
                            ''),
                        onTap: () =>
                            context.push('/ministers/${artist['id'] ?? ''}'),
                      ),
                  ],
                  if (hostName != null && hostName.isNotEmpty)
                    _InfoRow(
                      icon: Icons.person_outline,
                      title: 'Hosted By $hostName',
                    ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: Text(
                        description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: _mutedOnDark,
                          letterSpacing: -0.14,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 29),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.people_outline,
                        color: Color(0xFF757575),
                        size: 20,
                      ),
                      const SizedBox(width: 20),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Who's going", style: _largeWhite),
                            const SizedBox(height: 9),
                            Row(
                              children: [
                                AvatarStack(
                                  names: attendees.take(4).toList(),
                                  size: 30,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _joinText(
                                      attendees,
                                      _attendeeCount,
                                      _attending,
                                    ),
                                    style: const TextStyle(
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xB0FFFFFF),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          // Categories + comments on the surface sheet.
          SliverToBoxAdapter(
            child: Container(
              color: Theme.of(context).colorScheme.surface,
              padding: const EdgeInsets.fromLTRB(23, 24, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CategoryChips(type: 'event', id: widget.id),
                  const SizedBox(height: 16),
                  CommentsList(type: 'event', id: widget.id),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom strip of the app bar: host/attendee avatars + join line.
class _AttendeesStrip extends StatelessWidget implements PreferredSizeWidget {
  const _AttendeesStrip({
    required this.hostName,
    required this.attendees,
    required this.attendeeCount,
    required this.attending,
    required this.foreground,
  });

  final String? hostName;
  final List<String> attendees;
  final int attendeeCount;
  final bool attending;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final names = [
      if (hostName != null && hostName!.isNotEmpty) hostName!,
      ...attendees,
    ].take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: [
          const SizedBox(width: 60),
          AvatarStack(names: names, size: 24),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              _joinText(attendees, attendeeCount, attending),
              style: TextStyle(
                color: foreground.withValues(alpha: 0.75),
                fontStyle: FontStyle.italic,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(40);
}

/// "Are you going?" pill with join (check) / withdraw (cancel) actions.
class _AreYouGoing extends StatelessWidget {
  const _AreYouGoing({
    required this.going,
    required this.busy,
    required this.onJoin,
    required this.onLeave,
  });

  final bool going;
  final bool busy;
  final VoidCallback onJoin;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 27, top: 14, right: 5, bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        border: Border.all(
          color: going ? Colors.transparent : const Color(0xFFE7E4E9),
        ),
        color: going ? const Color(0xFF352641) : Colors.white,
      ),
      child: Row(
        children: [
          Icon(
            Icons.open_in_browser,
            size: 24,
            color: going ? _mutedOnDark : const Color(0xFF757575),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  going ? 'You are going' : 'Are you going?',
                  style: TextStyle(
                    color: going ? Colors.white : Colors.black,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  going ? 'Tap cancel to withdraw' : 'Tap check to join',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          if (going)
            Semantics(
              button: true,
              label: 'Withdraw attendance',
              child: GestureDetector(
                onTap: busy ? null : onLeave,
                child: Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF594F62),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: const Icon(
                    Icons.cancel,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: going ? 'Going' : 'Join event',
            child: GestureDetector(
              onTap: going || busy ? null : onJoin,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: going
                      ? const Color(0xFF594F62)
                      : const Color(0xFF58B2BE),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check, color: Colors.white, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Event image slider with dotted page indicator (bottom-left curve 100).
class _ImageSlider extends StatefulWidget {
  const _ImageSlider({required this.images});
  final List<String> images;

  @override
  State<_ImageSlider> createState() => _ImageSliderState();
}

class _ImageSliderState extends State<_ImageSlider>
    with SingleTickerProviderStateMixin {
  late TabController _controller;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _controller = _newController(widget.images.length);
  }

  TabController _newController(int length) {
    return TabController(vsync: this, length: length)
      ..addListener(_onTabChange);
  }

  void _onTabChange() {
    if (mounted && _controller.index != _page) {
      setState(() => _page = _controller.index);
    }
  }

  @override
  void didUpdateWidget(covariant _ImageSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.images.length != widget.images.length) {
      _controller.dispose();
      _page = 0;
      _controller = _newController(widget.images.length);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.images.isEmpty) return const SizedBox.shrink();
    return Stack(
      alignment: Alignment.center,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(100),
          ),
          child: SizedBox(
            height: 320,
            width: double.infinity,
            child: TabBarView(
              controller: _controller,
              children: widget.images
                  .map(
                    (url) => AppNetworkImage(
                      url: url,
                      fallbackIcon: Icons.event_outlined,
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        if (widget.images.length > 1)
          Positioned(
            bottom: 20,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.images.length; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _page
                          ? const Color(0xFFECF1F7)
                          : const Color(0x33BBD1EB),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    this.subtitle = '',
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF757575), size: 20),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title.isNotEmpty) Text(title, style: _largeWhite),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(subtitle, style: _smallWhite),
              ],
            ],
          ),
        ),
        if (onTap != null)
          const Icon(
            Icons.arrow_forward_ios,
            size: 14,
            color: Color(0xFF757575),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}

String _joinText(List<String> attendees, int count, bool attending) {
  if (attendees.isEmpty) {
    return count > 0 ? 'Join $count others' : 'Be the first to join';
  }
  final shown = attendees
      .take(2)
      .map((name) => name.split(RegExp(r'\s+')).first)
      .join(', ');
  final others = count - attendees.take(2).length;
  if (attending) {
    return others > 0
        ? 'You, $shown and $others others are going'
        : 'You and $shown are going';
  }
  return others > 0 ? 'Join $shown and $others others' : 'Join $shown';
}

DateTime? _parseDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

String _timeRange(DateTime? start, DateTime? end) {
  String fmt(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  if (start == null) return '';
  return end == null ? fmt(start) : '${fmt(start)} - ${fmt(end)}';
}

List<String> _namesOf(dynamic value) => (value is List ? value : const [])
    .whereType<Map>()
    .map((e) => (e['name'] ?? '').toString())
    .where((name) => name.isNotEmpty)
    .toList();

List<String> _stringsOf(dynamic value) => (value is List ? value : const [])
    .whereType<String>()
    .where((url) => url.isNotEmpty)
    .toList();

List<Map<String, dynamic>> _mapsOf(dynamic value) =>
    (value is List ? value : const [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
