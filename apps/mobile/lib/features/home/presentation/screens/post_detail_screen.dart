import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/engagement_bar.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../domain/timeline_item.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.id, this.accentColor});
  final String id;
  final Color? accentColor;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  PostDetail? _post;
  String _status = 'loading';
  int _page = 0;
  late bool _liked;
  late int _likeCount;
  final PageController _controller = PageController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(apiClientProvider).post(widget.id);
      if (mounted) {
        final post = PostDetail.fromJson(data);
        setState(() {
          _post = post;
          _liked = post.likedByMe;
          _likeCount = post.likeCount;
          _status = 'success';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'error');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleLike() {
    setState(() {
      _liked = !_liked;
      _likeCount += _liked ? 1 : -1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final theme = Theme.of(context);
    final surfaceColor = theme.scaffoldBackgroundColor;

    if (_status == 'loading') {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_status == 'error' || _post == null) {
      return const Scaffold(
        body: Center(child: Text('Could not load this post.')),
      );
    }

    final post = _post!;
    final images = [...post.images]
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    final hasImages = images.isNotEmpty;
    const curveRadius = 64.0;

    return Scaffold(
      backgroundColor: surfaceColor,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: hasImages ? 380 : 120,
            collapsedHeight: kToolbarHeight,
            pinned: true,
            stretch: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: surfaceColor,
            surfaceTintColor: Colors.transparent,
            foregroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.filter_list_rounded),
                onPressed: () {
                  // Hook up post actions / filter sheet here
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              titlePadding:
                  const EdgeInsets.only(left: 56, bottom: 16, right: 56),
              title: LayoutBuilder(
                builder: (context, constraints) {
                  final isCollapsed = constraints.maxHeight <=
                      kToolbarHeight + MediaQuery.paddingOf(context).top + 12;
                  return AnimatedOpacity(
                    opacity: isCollapsed ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: Text(
                      post.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
              background: ColoredBox(
                color: surfaceColor,
                child: hasImages
                    ? ClipPath(
                        clipper: const _HeroBottomRightCurveClipper(
                          radius: curveRadius,
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            PageView.builder(
                              controller: _controller,
                              itemCount: images.length,
                              onPageChanged: (index) =>
                                  setState(() => _page = index),
                              itemBuilder: (context, index) => Semantics(
                                label: images[index].altText ??
                                    'Post image ${index + 1}',
                                child: Hero(
                                  tag: 'post-image-${images[index].id}',
                                  child: AppNetworkImage(
                                    url: images[index].url,
                                    fallbackIcon: CupertinoIcons.photo,
                                  ),
                                ),
                              ),
                            ),
                            const IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x66000000),
                                      Color(0x00000000),
                                      Color(0x33000000),
                                    ],
                                    stops: [0.0, 0.4, 1.0],
                                  ),
                                ),
                              ),
                            ),
                            if (images.length > 1)
                              Positioned(
                                bottom: curveRadius + 14,
                                left: 0,
                                right: 0,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    for (var i = 0; i < images.length; i++)
                                      Container(
                                        width: i == _page ? 14 : 7,
                                        height: 7,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          color: i == _page
                                              ? Colors.white
                                              : Colors.white54,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      )
                    : Container(
                        color: widget.accentColor ?? theme.colorScheme.primary,
                      ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ColoredBox(
              color: surfaceColor,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      t.spacingLg,
                      t.spacingSm,
                      t.spacingLg,
                      t.spacingMd,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                post.title,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              onPressed: _toggleLike,
                              icon: Icon(
                                _liked
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: _liked
                                    ? theme.colorScheme.error
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${post.viewCount} views',
                              style: AppTextStyles.metadata(context),
                            ),
                            Text(
                              '$_likeCount likes',
                              style: AppTextStyles.metadata(context),
                            ),
                          ],
                        ),
                        if (hasImages && images[_page].caption != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            images[_page].caption!,
                            style: AppTextStyles.metadata(context),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Text(
                          post.body,
                          style: AppTextStyles.body(context).copyWith(
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Offstage(
                          offstage: true,
                          child: EngagementBar(
                            type: 'post',
                            id: post.id,
                            initialLiked: _liked,
                            initialLikeCount: _likeCount,
                            initialViewCount: post.viewCount,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: CommentsList(type: 'post', id: post.id),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cuts the bottom-right corner of the sliver hero so the sheet surface
/// visibly sweeps upward into the image.
class _HeroBottomRightCurveClipper extends CustomClipper<Path> {
  const _HeroBottomRightCurveClipper({this.radius = 64});
  final double radius;

  @override
  Path getClip(Size size) {
    final r = radius.clamp(0.0, size.height);
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(
        size.width,
        size.height,
        size.width - r,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _HeroBottomRightCurveClipper oldClipper) =>
      oldClipper.radius != radius;
}