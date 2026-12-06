import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../domain/comment.dart';

/// Reusable comment thread for media, posts, devotionals and events.
class CommentsList extends ConsumerStatefulWidget {
  const CommentsList({super.key, required this.type, required this.id});

  final String type;
  final String id;

  @override
  ConsumerState<CommentsList> createState() => _CommentsListState();
}

class _CommentsListState extends ConsumerState<CommentsList> {
  List<Comment> _comments = [];
  String _status = 'loading';
  String _error = '';
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ref
          .read(apiClientProvider)
          .comments(widget.type, widget.id);
      if (mounted) {
        setState(() {
          _comments = data
              .map((e) => Comment.fromJson((e as Map).cast<String, dynamic>()))
              .toList();
          _status = 'success';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _status = 'error';
          _error = '$e';
        });
      }
    }
  }

  Future<void> _submit() async {
    final body = _controller.text.trim();
    if (body.isEmpty) return;
    try {
      await ref
          .read(apiClientProvider)
          .addComment(widget.type, widget.id, body);
      _controller.clear();
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(title: 'Comments'),
        if (_status == 'loading')
          const Center(child: CircularProgressIndicator.adaptive()),
        if (_status == 'error')
          Text(_error, style: const TextStyle(color: Colors.red)),
        if (_status == 'success' && _comments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No comments yet. Be the first to share.'),
          ),
        for (final comment in _comments)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  comment.authorName ?? 'User',
                  style: AppTextStyles.section(context),
                ),
                SizedBox(height: 4),
                Text(comment.body, style: AppTextStyles.body(context)),
                if (comment.replyCount > 0)
                  Text(
                    '${comment.replyCount} replies',
                    style: AppTextStyles.metadata(context),
                  ),
              ],
            ),
          ),
        SizedBox(height: t.spacingSm),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  hintText: 'Add a comment',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ),
            SizedBox(width: t.spacingSm),
            CupertinoButton.filled(
              onPressed: _submit,
              child: const Icon(CupertinoIcons.arrow_up),
            ),
          ],
        ),
      ],
    );
  }
}
