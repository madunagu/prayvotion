
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/minister_profile.dart';

class MinisterDetailScreen extends ConsumerStatefulWidget {
  const MinisterDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<MinisterDetailScreen> createState() =>
      _MinisterDetailScreenState();
}

class _MinisterDetailScreenState
    extends ConsumerState<MinisterDetailScreen> {
  MinisterProfile? _profile;

  String _status = 'loading';
  String _error = '';

  bool _following = false;
  bool _busy = false;

  int _filter = 0;

  List<TrackCredit> _credits = const [];

  // ------------------------------------------------------------
  // DESIGN TOKENS
  // ------------------------------------------------------------

  static const Color _background = Color(0xFF09070B);
  static const Color _surface = Color(0xFF302039);
  static const Color _surfaceLight = Color(0xFF3A2945);
  static const Color _accent = Color(0xFF9856B6);
  static const Color _textPrimary = Color(0xFFF7F2FA);
  static const Color _textSecondary = Color(0xFFB9AABD);
  static const Color _divider = Color(0xFF493653);

  static const double _radius = 25;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ------------------------------------------------------------
  // DATA
  // ------------------------------------------------------------

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
    });

    try {
      final profile = MinisterProfile.fromJson(
        await ref.read(apiClientProvider).ministerProfile(widget.id),
      );

      if (!mounted) return;

      setState(() {
        _profile = profile;
        _following = profile.following;
        _credits = profile.media.map(TrackCredit.fromJson).toList();
        _status = 'success';
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _status = 'error';
        _error = '$error';
      });
    }
  }

  Future<void> _toggleFollow() async {
    if (_busy) return;

    setState(() => _busy = true);

    final api = ref.read(apiClientProvider);

    try {
      if (_following) {
        await api.unfollow('artists', widget.id);
      } else {
        await api.follow('artists', widget.id);
      }

      if (!mounted) return;

      setState(() {
        _following = !_following;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _busy = false;
        _error = '$error';
      });
    }
  }

  bool _matchesFilter(TrackCredit credit) {
    return switch (_filter) {
      1 => credit.mediaType != 'video',
      2 => credit.mediaType == 'video',
      _ => true,
    };
  }

  // ------------------------------------------------------------
  // IMAGE ADAPTER
  //
  // Supports common image property names without requiring
  // changes to the existing MinisterProfile model.
  // ------------------------------------------------------------

  String? _profileImageUrl() {
    final dynamic p = _profile;

    if (p == null) return null;

    final readers = <String? Function()>[
      () => p.coverImageUrl as String?,
      () => p.coverUrl as String?,
      () => p.imageUrl as String?,
      () => p.photoUrl as String?,
      () => p.avatarUrl as String?,
    ];

    for (final read in readers) {
      try {
        final value = read();

        if (value != null && value.trim().isNotEmpty) {
          return value;
        }
      } catch (_) {
        // Try the next supported property.
      }
    }

    return null;
  }

  // ------------------------------------------------------------
  // HELPERS
  // ------------------------------------------------------------

  String _eventDate(dynamic value) {
    if (value == null) return '';

    final raw = value.toString();
    final date = DateTime.tryParse(raw);

    if (date == null) return raw;

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _eventRole(Map<String, dynamic> event) {
    return event['role_label']?.toString() ??
        event['role']?.toString() ??
        'Featured minister';
  }

  String _organisationRole(Map<String, dynamic> org) {
    return org['role_label']?.toString() ??
        org['role']?.toString() ??
        '';
  }

  // ------------------------------------------------------------
  // ROOT
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    if (_status == 'loading') {
      return const Scaffold(
        backgroundColor: _background,
        body: Center(
          child: CupertinoActivityIndicator(
            color: _accent,
            radius: 14,
          ),
        ),
      );
    }

    if (_status == 'error' && _profile == null) {
      return Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: AppAsyncState(
            status: 'error',
            error: _error,
            onRetry: _load,
          ),
        ),
      );
    }

    final profile = _profile!;
    final visible = _credits.where(_matchesFilter).toList();

    return Scaffold(
      backgroundColor: _background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          _buildCover(profile),

          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileInformation(profile),

                if (_error.isNotEmpty)
                  _buildErrorMessage(),

                _buildMediaSection(visible),

                if (profile.events.isNotEmpty)
                  _buildEventsSection(profile.events),

                if (profile.organisations.isNotEmpty)
                  _buildOrganisationsSection(
                    profile.organisations,
                  ),

                const SizedBox(height: 45),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // COVER / SLIVER APP BAR
  // ------------------------------------------------------------

  Widget _buildCover(MinisterProfile profile) {
    final imageUrl = _profileImageUrl();

    return SliverAppBar(
      expandedHeight: 340,
      collapsedHeight: 64,
      pinned: true,
      stretch: true,
      elevation: 0,
      backgroundColor: _background,
      surfaceTintColor: Colors.transparent,

      leading: Padding(
        padding: const EdgeInsets.all(7),
        child: _circleButton(
          icon: CupertinoIcons.back,
          onTap: () => context.pop(),
        ),
      ),

      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: _circleButton(
            icon: CupertinoIcons.ellipsis,
            onTap: () {
              // Add profile actions here.
            },
          ),
        ),
      ],

      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          return FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            stretchModes: const [
              StretchMode.zoomBackground,
              StretchMode.fadeTitle,
            ],
            titlePadding: const EdgeInsets.only(
              left: 22,
              bottom: 19,
            ),

            title: Text(
              profile.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.4,
              ),
            ),

            background: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl != null)
                  Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        _coverPlaceholder(),
                  )
                else
                  _coverPlaceholder(),

                // Dark gradient for text contrast.
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Colors.transparent,
                        Color(0x66000000),
                        Color(0xEE09070B),
                      ],
                      stops: [0, 0.35, 0.68, 1],
                    ),
                  ),
                ),

                // Minister's name at the bottom of the cover.
                Positioned(
                  left: 22,
                  right: 22,
                  bottom: 58,
                  child: Text(
                    profile.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 35,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.2,
                      height: 1.05,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _coverPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF594064),
            Color(0xFF261A30),
            Color(0xFF100B13),
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          CupertinoIcons.person_crop_circle,
          size: 90,
          color: Color(0x665C4566),
        ),
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            color: Colors.white,
            size: 21,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // PROFILE INFORMATION
  // ------------------------------------------------------------

  Widget _buildProfileInformation(MinisterProfile profile) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _statItem(
                '${profile.mediaCount}',
                'Media',
              ),
              const SizedBox(width: 25),
              _statItem(
                '${profile.eventsFeaturedCount}',
                'Events',
              ),
              const SizedBox(width: 25),
              _statItem(
                '${profile.churchTeamsCount}',
                'Teams',
              ),
              const Spacer(),

              // Follow button.
              SizedBox(
                height: 42,
                child: FilledButton(
                  onPressed: _busy ? null : _toggleFollow,
                  style: FilledButton.styleFrom(
                    backgroundColor: _following
                        ? _surfaceLight
                        : _accent,
                    disabledBackgroundColor: _surfaceLight,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: _busy
                      ? const CupertinoActivityIndicator(
                          color: Colors.white,
                        )
                      : Text(
                          _following ? 'Following' : 'Follow',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),

          if ((profile.aliases).isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Also known as ${profile.aliases.join(', ')}',
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12,
              ),
            ),
          ],

          if ((profile.description ?? '').isNotEmpty) ...[
            const SizedBox(height: 20),

            const Text(
              'ABOUT',
              style: TextStyle(
                color: _textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
              ),
            ),

            const SizedBox(height: 10),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(_radius),
              ),
              child: Text(
                profile.description!,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  height: 1.75,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statItem(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // MEDIA
  // ------------------------------------------------------------

  Widget _buildMediaSection(List<TrackCredit> visible) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            'Music & videos',
            subtitle: '${_credits.length} published items',
          ),

          const SizedBox(height: 18),

          // Rounded segmented selector.
          Container(
            height: 46,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                _mediaTab('ALL', 0),
                _mediaTab('SONGS', 1),
                _mediaTab('VIDEOS', 2),
              ],
            ),
          ),

          const SizedBox(height: 18),

          if (visible.isEmpty)
            _emptyState(
              icon: CupertinoIcons.music_note,
              title: 'Nothing here yet',
              description: 'Published music and videos will appear here.',
            )
          else
            ...visible.map(_mediaCard),
        ],
      ),
    );
  }

  Widget _mediaTab(String label, int index) {
    final selected = _filter == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _accent : Colors.transparent,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _mediaCard(TrackCredit credit) {
    final isVideo = credit.mediaType == 'video';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: _surface,
        borderRadius: BorderRadius.circular(_radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/media/${credit.mediaId}'),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                // Artwork placeholder.
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF79538A),
                        Color(0xFF25182F),
                      ],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        isVideo
                            ? CupertinoIcons.videocam_fill
                            : CupertinoIcons.music_note,
                        color: Colors.white.withOpacity(0.8),
                        size: 29,
                      ),
                      Positioned(
                        right: 7,
                        bottom: 7,
                        child: Icon(
                          isVideo
                              ? CupertinoIcons.play_circle_fill
                              : CupertinoIcons.waveform,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        credit.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Text(
                        [
                          isVideo ? 'Video' : 'Song',
                          if (credit.label.isNotEmpty)
                            credit.label,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 11,
                        ),
                      ),

                      if (credit.people.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          HierarchyPerson.namesOf(credit.people),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFD0B5DB),
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                const Icon(
                  CupertinoIcons.chevron_right,
                  color: _textSecondary,
                  size: 17,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // EVENTS
  // ------------------------------------------------------------

  Widget _buildEventsSection(List<dynamic> events) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 30, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            'Featured events',
            subtitle: 'Events and appearances',
          ),

          const SizedBox(height: 18),

          ...events.map((rawEvent) {
            final event = Map<String, dynamic>.from(rawEvent);

            final name = event['name']?.toString() ?? 'Event';
            final date = _eventDate(event['starts_at']);
            final role = _eventRole(event);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: _surface,
                borderRadius: BorderRadius.circular(_radius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (event['id'] != null) {
                      context.push('/events/${event['id']}');
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        // Event identity.
                        Container(
                          width: 58,
                          height: 62,
                          decoration: BoxDecoration(
                            color: _surfaceLight,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            CupertinoIcons.calendar,
                            color: Color(0xFFC28DD6),
                            size: 25,
                          ),
                        ),

                        const SizedBox(width: 14),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),

                              const SizedBox(height: 7),

                              Text(
                                role,
                                style: const TextStyle(
                                  color: Color(0xFFC28DD6),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),

                              if (date.isNotEmpty) ...[
                                const SizedBox(height: 5),
                                Text(
                                  date,
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const Icon(
                          CupertinoIcons.chevron_right,
                          color: _textSecondary,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // CHURCH TEAMS / ORGANISATIONS
  // ------------------------------------------------------------

  Widget _buildOrganisationsSection(
    List<dynamic> organisations,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 30, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            'Church teams',
            subtitle: 'Ministry and affiliations',
          ),

          const SizedBox(height: 18),

          ...organisations.map((rawOrg) {
            final org = Map<String, dynamic>.from(rawOrg);

            final name = org['name']?.toString() ?? 'Church';
            final role = _organisationRole(org);

            return Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _surfaceLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      CupertinoIcons.person_2_fill,
                      color: Color(0xFFC28DD6),
                      size: 20,
                    ),
                  ),

                  const SizedBox(width: 13),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),

                        if (role.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            role,
                            style: const TextStyle(
                              color: _textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // SHARED COMPONENTS
  // ------------------------------------------------------------

  Widget _sectionHeading(
    String title, {
    String? subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),

              if (subtitle != null) ...[
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 35,
      ),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: const Color(0xFFB58BC6),
            size: 32,
          ),

          const SizedBox(height: 13),

          Text(
            title,
            style: const TextStyle(
              color: _textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorMessage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF49252E),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.exclamationmark_circle,
              color: Colors.white,
              size: 17,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                _error,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
