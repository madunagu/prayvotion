import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/timeline_item.dart';

class DevotionalDetailScreen extends ConsumerStatefulWidget {
  const DevotionalDetailScreen({super.key, required this.id, this.accentColor});
  final String id;
  final Color? accentColor;

  @override
  ConsumerState<DevotionalDetailScreen> createState() =>
      _DevotionalDetailScreenState();
}

class _DevotionalDetailScreenState
    extends ConsumerState<DevotionalDetailScreen> {
  DevotionalDetail? _devotional;
  String _status = 'loading';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).devotional(widget.id);
      if (mounted) {
        setState(() {
          _devotional = DevotionalDetail.fromJson(data);
          _status = 'success';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'error');
    }
  }

  Widget _scripture(BuildContext context, ScriptureRef refItem) => Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(refItem.label, style: AppTextStyles.section(context)),
        if (refItem.text != null)
          Text(refItem.text!, style: AppTextStyles.body(context)),
        Text(refItem.translation, style: AppTextStyles.metadata(context)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    if (_status == 'loading') {
      return const CupertinoPageScaffold(
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_status == 'error' || _devotional == null) {
      return const CupertinoPageScaffold(
        child: Center(child: Text('Could not load this devotional.')),
      );
    }
    final d = _devotional!;

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(d.title),
        backgroundColor: widget.accentColor,
      ),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.spacingMd),
          children: [
            if (d.imageUrl != null && d.imageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AppNetworkImage(
                  url: d.imageUrl!,
                  fallbackIcon: CupertinoIcons.book,
                  height: 180,
                ),
              ),
            SizedBox(height: t.spacingSm),
            Text(d.title, style: AppTextStyles.display(context)),
            EngagementBar(
              type: 'devotional',
              id: d.id,
              initialLiked: d.likedByMe,
              initialLikeCount: d.likeCount,
              initialViewCount: d.viewCount,
            ),
            if (d.summary != null)
              Text(d.summary!, style: AppTextStyles.body(context)),
            if (d.body != null) ...[
              SizedBox(height: t.spacingSm),
              Text(d.body!, style: AppTextStyles.body(context)),
            ],
            if (d.themeScriptures.isNotEmpty) ...[
              AppSectionHeader(title: 'Theme scripture'),
              for (final s in d.themeScriptures) _scripture(context, s),
            ],
            AppSectionHeader(title: 'Prayer points'),
            for (final point in d.prayerPoints)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${point.sequence}. ${point.title ?? 'Prayer'}',
                      style: AppTextStyles.section(context),
                    ),
                    SizedBox(height: 6),
                    Text(point.body, style: AppTextStyles.body(context)),
                    for (final s in point.scriptures) _scripture(context, s),
                  ],
                ),
              ),
            const Divider(height: 32),
            CommentsList(type: 'devotional', id: d.id),
          ],
        ),
      ),
    );
  }
}
