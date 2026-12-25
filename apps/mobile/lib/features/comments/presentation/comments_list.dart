import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_tokens.dart';
import '../../../core/api/api_providers.dart';
import '../../../core/widgets/app_widgets.dart';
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
    return Material(
      type: MaterialType.transparency,
      child: Column(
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
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final entry in _reactionIcons.entries)
                        InputChip(
                          selected: _mineFor(comment) == entry.key,
                          showCheckmark: false,
                          avatar: Icon(entry.value, size: 14),
                          label: Text(
                            (_countsFor(comment)[entry.key] ?? 0) > 0
                                ? '${entry.key} ${_countsFor(comment)[entry.key]}'
                                : entry.key,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onSelected: (_) => _react(comment, entry.key),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          SizedBox(height: t.spacingSm),
          // Row(
          //   children: [
          //     Expanded(
          //       child: CupertinoTextField(
          //         controller: _controller,
          //         placeholder: 'Add a comment',
          //         maxLines: 2,
          //       ),
          //     ),
          //     SizedBox(width: t.spacingSm),
          //     CupertinoButton.filled(
          //       onPressed: _submit,
          //       child: const Icon(CupertinoIcons.arrow_up),
          //     ),
          //   ],
          // ),
        ],
      ),
    );
  }
}
