import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../comments/presentation/category_chips.dart';
import '../../../comments/presentation/comments_list.dart';

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({super.key, required this.id, this.accentColor});
  final String id;
  final Color? accentColor;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  Map<String, dynamic>? _event;
  String _status = 'loading';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).event(widget.id);
      if (mounted) {
        setState(() {
          _event = data;
          _status = 'success';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'error');
    }
  }

  Future<void> _toggleAttendance() async {
    final attending = _event?['attending'] as bool? ?? false;
    try {
      final api = ref.read(apiClientProvider);
      if (attending) {
        await api.leaveEvent(widget.id);
      } else {
        await api.joinEvent(widget.id);
      }
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    if (_status == 'loading') {
      return const CupertinoPageScaffold(
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_status == 'error' || _event == null) {
      return const CupertinoPageScaffold(
        child: Center(child: Text('Could not load this event.')),
      );
    }

    final event = _event!;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text((event['name'] ?? 'Event').toString()),
        backgroundColor: widget.accentColor,
      ),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.spacingMd),
          children: [
            AppSectionHeader(title: (event['name'] ?? 'Event').toString()),
            if (event['description'] != null)
              Text(
                event['description'].toString(),
                style: AppTextStyles.body(context),
              ),
            SizedBox(height: t.spacingSm),
            Text(
              'Starts: ${event['starts_at'] ?? 'TBA'}',
              style: AppTextStyles.metadata(context),
            ),
            if (event['ends_at'] != null)
              Text(
                'Ends: ${event['ends_at']}',
                style: AppTextStyles.metadata(context),
              ),
            SizedBox(height: t.spacingSm),
            Text(
              '${event['attendee_count'] ?? event['attendeeCount'] ?? 0} attending',
              style: AppTextStyles.metadata(context),
            ),
            SizedBox(height: t.spacingSm),
            AppPrimaryButton(
              label: event['attending'] == true ? 'You are going' : 'Going',
              icon: event['attending'] == true
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.arrow_up_right_circle,
              onPressed: _toggleAttendance,
            ),
            SizedBox(height: t.spacingSm),
            CategoryChips(type: 'event', id: widget.id),
            const Divider(height: 32),
            CommentsList(type: 'event', id: widget.id),
          ],
        ),
      ),
    );
  }
}
