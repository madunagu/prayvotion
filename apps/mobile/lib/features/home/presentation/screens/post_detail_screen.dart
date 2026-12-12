import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../comments/presentation/comments_list.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/engagement_bar.dart';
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
        setState(() {
          _post = PostDetail.fromJson(data);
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

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    if (_status == 'loading') {
      return const CupertinoPageScaffold(
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (_status == 'error' || _post == null) {
      return const CupertinoPageScaffold(
        child: Center(child: Text('Could not load this post.')),
      );
    }

    final images = _post!.images
      ..sort((a, b) => a.sequence.compareTo(b.sequence));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(_post!.title),
        backgroundColor: widget.accentColor,
      ),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.spacingMd),
          children: [
            if (images.isNotEmpty) ...[
              SizedBox(
                height: 260,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: images.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) => Semantics(
                    label: images[index].altText ?? 'Post image ${index + 1}',
                    child: Hero(
                      tag: 'post-image-${images[index].id}',
                      child: AppNetworkImage(
                        url: images[index].url,
                        fallbackIcon: CupertinoIcons.photo,
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < images.length; i++)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _page
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                ],
              ),
              if (images[_page].caption != null)
                Text(
                  images[_page].caption!,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.metadata(context),
                ),
              SizedBox(height: t.spacingMd),
            ],
            EngagementBar(
              type: 'post',
              id: _post!.id,
              initialLiked: _post!.likedByMe,
              initialLikeCount: _post!.likeCount,
              initialViewCount: _post!.viewCount,
            ),
            SizedBox(height: t.spacingSm),
            Text(_post!.body, style: AppTextStyles.body(context)),
            const Divider(height: 32),
            CommentsList(type: 'post', id: _post!.id),
          ],
        ),
      ),
    );
  }
}
