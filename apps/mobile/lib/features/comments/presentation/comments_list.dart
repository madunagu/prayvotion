import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/api/api_providers.dart';
import '../domain/comment.dart';

/// Reusable comment thread for media, posts, devotionals and events.
class CommentsList extends ConsumerStatefulWidget {
  const CommentsList({super.key, required this.type, required this.id});

  final String type;
  final String id;

  @override
  ConsumerState<CommentsList> createState() => _CommentsListState();
}

const _reactionIcons = <String, IconData>{
  'like': Icons.thumb_up_outlined,
  'love': Icons.favorite_outline,
  'pray': Icons.self_improvement_outlined,
  'amen': Icons.celebration_outlined,
  'fire': Icons.local_fire_department_outlined,
};

class _CommentsListState extends ConsumerState<CommentsList> {
  List<Comment> _comments = [];
  String _status = 'loading';
  String _error = '';
  final _controller = TextEditingController();
  String? _replyToId;
  final Map<String, Map<String, int>> _countOverrides = {};
  final Map<String, String?> _mineOverrides = {};

  Map<String, int> _countsFor(Comment comment) =>
      _countOverrides[comment.id] ?? comment.reactionCounts;

  String? _mineFor(Comment comment) => _mineOverrides.containsKey(comment.id)
      ? _mineOverrides[comment.id]
      : comment.myReaction;

  Future<void> _react(Comment comment, String reaction) async {
    final api = ref.read(apiClientProvider);
    final previousCounts = _countsFor(comment);
    final previousMine = _mineFor(comment);
    final removing = previousMine == reaction;
    final optimistic = {...previousCounts};
    if (previousMine != null) {
      optimistic[previousMine] = ((optimistic[previousMine] ?? 1) - 1).clamp(
        0,
        1 << 30,
      );
    }
    if (!removing) {
      optimistic[reaction] = (optimistic[reaction] ?? 0) + 1;
    }
    setState(() {
      _countOverrides[comment.id] = optimistic;
      _mineOverrides[comment.id] = removing ? null : reaction;
    });
    try {
      final summary = removing
          ? await api.removeReaction(comment.id)
          : await api.setReaction(comment.id, reaction);
      if (!mounted) return;
      setState(() {
        _countOverrides[comment.id] = Comment.reactionCountsOf(summary);
        _mineOverrides[comment.id] = Comment.myReactionOf(summary);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _countOverrides[comment.id] = previousCounts;
        _mineOverrides[comment.id] = previousMine;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save reaction.')));
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.id.isNotEmpty) _load();
  }

  @override
  void didUpdateWidget(CommentsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id && widget.id.isNotEmpty) _load();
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
          .addComment(widget.type, widget.id, body, parentId: _replyToId);
      _controller.clear();
      if (mounted) setState(() => _replyToId = null);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Widget _commentCard(Comment comment, {bool isReply = false}) {
    final name = comment.authorName ?? 'User';
    final initial = name.isNotEmpty ? name.trim()[0].toUpperCase() : 'U';
    final counts = _countsFor(comment);
    final mine = _mineFor(comment);
    final liked = mine != null;
    final totalReactions = counts.values.fold<int>(0, (a, b) => a + b);

    return Padding(
      padding: EdgeInsets.only(left: isReply ? 44 : 0, top: 10, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: isReply ? 14 : 18,
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Text(
              initial,
              style: TextStyle(
                fontSize: isReply ? 11 : 13,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: AppTextStyles.body(context),
                    children: [
                      TextSpan(
                        text: '$name ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: comment.body),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (totalReactions > 0) ...[
                      Text(
                        '$totalReactions ${totalReactions == 1 ? 'like' : 'likes'}',
                        style: AppTextStyles.metadata(context),
                      ),
                      const SizedBox(width: 12),
                    ],
                    if (!isReply)
                      GestureDetector(
                        onTap: () => setState(() => _replyToId = comment.id),
                        child: Text(
                          'Reply',
                          style: AppTextStyles.metadata(context)
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    if (comment.replyCount > 0 && !isReply) ...[
                      const SizedBox(width: 12),
                      Text(
                        'View ${comment.replyCount} ${comment.replyCount == 1 ? 'reply' : 'replies'}',
                        style: AppTextStyles.metadata(context),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _react(comment, mine ?? 'like'),
            onLongPress: () => _showReactionPicker(comment),
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                size: 18,
                color: liked
                    ? Colors.redAccent
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showReactionPicker(Comment comment) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final entry in _reactionIcons.entries)
                ActionChip(
                  avatar: Icon(entry.value, size: 18),
                  label: Text(entry.key),
                  onPressed: () {
                    Navigator.of(context).pop();
                    _react(comment, entry.key);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    if (widget.id.isEmpty) return const SizedBox.shrink();
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Comments',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          if (_status == 'loading')
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator.adaptive()),
            ),
          if (_status == 'error') ...[
            Text(
              _error,
              style: TextStyle(
                color: CupertinoColors.destructiveRed.resolveFrom(context),
              ),
            ),
            CupertinoButton(onPressed: _load, child: const Text('Retry')),
          ],
          if (_status == 'success' && _comments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No comments yet. Be the first to share.',
                style: AppTextStyles.metadata(context),
              ),
            ),
          for (final comment in _comments) ...[
            _commentCard(comment),
            for (final reply in comment.replies)
              _commentCard(reply, isReply: true),
          ],
          if (_replyToId != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Text('Replying to comment', style: AppTextStyles.metadata(context)),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _replyToId = null),
                    child: Text(
                      'Cancel',
                      style: AppTextStyles.metadata(context).copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(height: t.spacingSm),
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  CupertinoIcons.person_fill,
                  size: 16,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CupertinoTextField(
                  controller: _controller,
                  placeholder: _replyToId != null
                      ? 'Add a reply...'
                      : 'Add a comment...',
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  maxLines: 4,
                  minLines: 1,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _submit,
                child: Text(
                  'Post',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
