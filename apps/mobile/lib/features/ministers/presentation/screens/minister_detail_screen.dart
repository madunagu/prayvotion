import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/minister_profile.dart';

/// Minister profile (plan §5.2.1 + people hierarchy): About, Songs/Videos
/// (each with this person's track role/order), Featured at events, and
/// Church teams. Backed by the canonical
/// `GET /catalogue/artists/{id}/profile` aggregation.
class MinisterDetailScreen extends ConsumerStatefulWidget {
  const MinisterDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<MinisterDetailScreen> createState() =>
      _MinisterDetailScreenState();
}

class _MinisterDetailScreenState extends ConsumerState<MinisterDetailScreen> {
  MinisterProfile? _profile;
  String _status = 'loading';
  String _error = '';
  bool _following = false;
  bool _busy = false;
  int _filter = 0; // 0 all, 1 audio/songs, 2 video
  List<TrackCredit> _credits = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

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
      if (mounted) {
        setState(() {
          _status = 'error';
          _error = '$error';
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    setState(() => _busy = true);
    final api = ref.read(apiClientProvider);
    try {
      if (_following) {
        await api.unfollow('artists', widget.id);
      } else {
        await api.follow('artists', widget.id);
      }
      if (mounted) {
        setState(() {
          _following = !_following;
          _busy = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$error';
        });
      }
    }
  }

  bool _matchesFilter(TrackCredit credit) => switch (_filter) {
    1 => credit.mediaType != 'video',
    2 => credit.mediaType == 'video',
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final profile = _profile;
    final visible = _credits.where(_matchesFilter).toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(profile?.name ?? 'Minister'),
      ),
      child: SafeArea(
        child: _status == 'loading'
            ? const Center(child: CupertinoActivityIndicator())
            : _status == 'error' && profile == null
            ? AppAsyncState(status: 'error', error: _error, onRetry: _load)
            : ListView(
                padding: EdgeInsets.all(t.spacingMd),
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 44,
                      child: Text(
                        (profile?.name.isNotEmpty ?? false)
                            ? profile!.name[0]
                            : '?',
                        style: const TextStyle(fontSize: 32),
                      ),
                    ),
                  ),
                  SizedBox(height: t.spacingSm),
                  Text(
                    profile?.name ?? '',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(context),
                  ),
                  if ((profile?.description ?? '').isNotEmpty)
                    Text(
                      profile!.description!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(context),
                    ),
                  if ((profile?.aliases ?? []).isNotEmpty)
                    Text(
                      'Also known as: ${profile!.aliases.join(', ')}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.metadata(context),
                    ),
                  Text(
                    '${profile?.mediaCount ?? 0} songs · '
                    '${profile?.eventsFeaturedCount ?? 0} featured · '
                    '${profile?.churchTeamsCount ?? 0} church teams',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.metadata(context),
                  ),
                  SizedBox(height: t.spacingSm),
                  Center(
                    child: CupertinoButton.filled(
                      onPressed: _busy ? null : _toggleFollow,
                      child: Text(_following ? 'Following' : 'Follow'),
                    ),
                  ),
                  AppSectionHeader(title: 'Songs & videos'),
                  AppSegmentedControl<int>(
                    values: const [0, 1, 2],
                    labels: const ['All', 'Songs', 'Videos'],
                    selected: _filter,
                    onChanged: (value) => setState(() => _filter = value),
                  ),
                  SizedBox(height: t.spacingSm),
                  if (visible.isEmpty)
                    const Text('No published songs or videos yet.')
                  else
                    for (final credit in visible)
                      AppListRow(
                        title: credit.title,
                        subtitle: [
                          credit.mediaType,
                          if (credit.label.isNotEmpty) credit.label,
                          if (credit.people.isNotEmpty)
                            HierarchyPerson.namesOf(credit.people),
                        ].join(' · '),
                        leading: Icon(
                          credit.mediaType == 'video'
                              ? CupertinoIcons.videocam
                              : CupertinoIcons.music_note,
                        ),
                        onTap: () => context.push('/media/${credit.mediaId}'),
                      ),
                  if ((profile?.events ?? []).isNotEmpty) ...[
                    AppSectionHeader(title: 'Featured at events'),
                    for (final event in profile!.events)
                      AppListRow(
                        title: event['name']?.toString() ?? 'Event',
                        subtitle: [
                          event['role_label']?.toString() ??
                              event['role']?.toString() ??
                              '',
                          event['starts_at']?.toString() ?? '',
                        ].where((s) => s.isNotEmpty).join(' · '),
                        leading: const Icon(CupertinoIcons.calendar),
                        onTap: () => context.push('/events/${event['id']}'),
                      ),
                  ],
                  if ((profile?.organisations ?? []).isNotEmpty) ...[
                    AppSectionHeader(title: 'Church teams'),
                    for (final org in profile!.organisations)
                      AppListRow(
                        title: org['name']?.toString() ?? 'Church',
                        subtitle:
                            (org['role_label']?.toString() ??
                            org['role']?.toString() ??
                            ''),
                        leading: const Icon(CupertinoIcons.person_2),
                      ),
                  ],
                ],
              ),
      ),
    );
  }
}
