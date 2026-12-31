import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../comments/presentation/comments_list.dart';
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
  final PageController _carouselController =
      PageController(viewportFraction: 0.86);

  static const _defaultBg = Color(0xFF21122E);
  static const _cardColor = Color(0xFF2F1F3E);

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

  @override
  void dispose() {
    _carouselController.dispose();
    super.dispose();
  }

  void _showScriptureSheet(BuildContext context, ScriptureRef refItem) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(
          24,
          12,
          24,
          MediaQuery.paddingOf(sheetContext).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    refItem.label,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    refItem.translation,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              refItem.text ?? 'Scripture text is not available for this verse.',
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scriptureChip(BuildContext context, ScriptureRef refItem) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showScriptureSheet(context, refItem),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                CupertinoIcons.book_fill,
                size: 14,
                color: Colors.white70,
              ),
              const SizedBox(width: 6),
              Text(
                refItem.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: Colors.white54,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _darkCard({required Widget child}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(28),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final bgColor = widget.accentColor ?? _defaultBg;

    if (_status == 'loading') {
      return const Scaffold(
        backgroundColor: _defaultBg,
        body: Center(
          child: CircularProgressIndicator.adaptive(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      );
    }
    if (_status == 'error' || _devotional == null) {
      return const Scaffold(
        backgroundColor: _defaultBg,
        body: Center(
          child: Text(
            'Could not load this devotional.',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    final d = _devotional!;
    final hasImage = d.imageUrl != null && d.imageUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(64),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                MediaQuery.paddingOf(context).top + 8,
                16,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.black54,
                        ),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: Colors.black54,
                        ),
                        onPressed: () {
                          // Hook up settings / options sheet here
                        },
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                color: Colors.black,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                              ),
                        ),
                        if (d.summary != null && d.summary!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            d.summary!,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Colors.black45,
                                  fontStyle: FontStyle.italic,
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
          if (hasImage || d.themeScriptures.isNotEmpty)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 220,
                child: Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 8),
                  child: PageView.builder(
                    controller: _carouselController,
                    itemCount: hasImage ? 1 : d.themeScriptures.length,
                    itemBuilder: (context, index) {
                      final scripture = d.themeScriptures.isNotEmpty
                          ? d.themeScriptures[index % d.themeScriptures.length]
                          : null;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: Material(
                            color: _cardColor,
                            child: InkWell(
                              onTap: scripture == null
                                  ? null
                                  : () => _showScriptureSheet(
                                        context,
                                        scripture,
                                      ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (hasImage)
                                    AppNetworkImage(
                                      url: d.imageUrl!,
                                      fallbackIcon: CupertinoIcons.book,
                                    ),
                                  const DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Color(0x11000000),
                                          Color(0xB3000000),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 20,
                                    right: 20,
                                    bottom: 18,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (scripture != null)
                                          Text(
                                            scripture.label,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        const SizedBox(height: 4),
                                        Text(
                                          scripture != null
                                              ? '${scripture.translation} · Tap to read'
                                              : d.title,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: EngagementBar(
                type: 'devotional',
                id: d.id,
                initialLiked: d.likedByMe,
                initialLikeCount: d.likeCount,
                initialViewCount: d.viewCount,
              ),
            ),
          ),
          if (d.body != null && d.body!.isNotEmpty)
            SliverToBoxAdapter(
              child: _darkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Description',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      d.body!,
                      style: AppTextStyles.body(context).copyWith(
                        color: Colors.white70,
                        height: 1.5,
                      ),
                    ),
                    if (d.themeScriptures.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in d.themeScriptures)
                            _scriptureChip(context, s),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (d.prayerPoints.isNotEmpty)
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final point = d.prayerPoints[index];
                  return _darkCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${point.sequence}. ${point.title ?? 'Prayer'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          point.body,
                          style: AppTextStyles.body(context).copyWith(
                            color: Colors.white70,
                            height: 1.5,
                          ),
                        ),
                        if (point.scriptures.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in point.scriptures)
                                _scriptureChip(context, s),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
                childCount: d.prayerPoints.length,
              ),
            ),
          SliverToBoxAdapter(
            child: _darkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Comments',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: t.spacingSm),
                  Theme(
                    data: Theme.of(context).copyWith(
                      brightness: Brightness.dark,
                    ),
                    child: CommentsList(type: 'devotional', id: d.id),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 16,
            ),
          ),
        ],
      ),
    );
  }
}