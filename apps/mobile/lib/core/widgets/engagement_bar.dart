import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_tokens.dart';
import '../api/api_providers.dart';

/// Compact count label: 999 -> "999", 1500 -> "1.5k".
String formatEngagementCount(int value) {
  if (value < 1000) return '$value';
  final label = (value / 1000).toStringAsFixed(1);
  return '${label.replaceAll(RegExp(r'\.0$'), '')}k';
}

/// Like button + like/view counts for a piece of content
/// (media, event, post or devotional). Records one view when created
/// (detail screens only) and toggles the like via the engagement API,
/// optimistically, rolling back on failure.
class EngagementBar extends ConsumerStatefulWidget {
  const EngagementBar({
    super.key,
    required this.type,
    required this.id,
    this.initialLiked = false,
    this.initialLikeCount = 0,
    this.initialViewCount = 0,
    this.recordView = true,
  });

  final String type;
  final String id;
  final bool initialLiked;
  final int initialLikeCount;
  final int initialViewCount;
  final bool recordView;

  @override
  ConsumerState<EngagementBar> createState() => _EngagementBarState();
}

class _EngagementBarState extends ConsumerState<EngagementBar> {
  late bool _liked;
  late int _likes;
  late int _views;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _liked = widget.initialLiked;
    _likes = widget.initialLikeCount;
    _views = widget.initialViewCount;
    if (widget.recordView && widget.id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _recordView());
    }
  }

  void _apply(Map<String, dynamic> data) {
    setState(() {
      _liked = data['liked_by_me'] == true;
      _likes = (data['like_count'] as num?)?.toInt() ?? _likes;
      _views = (data['view_count'] as num?)?.toInt() ?? _views;
    });
  }

  Future<void> _recordView() async {
    try {
      final data = await ref
          .read(apiClientProvider)
          .recordContentView(widget.type, widget.id);
      if (mounted) _apply(data);
    } catch (_) {
      // View recording is best-effort; counts from the payload still show.
    }
  }

  Future<void> _toggle() async {
    if (_busy || widget.id.isEmpty) return;
    final previousLiked = _liked;
    final previousLikes = _likes;
    setState(() {
      _busy = true;
      _liked = !_liked;
      _likes = (_likes + (_liked ? 1 : -1)).clamp(0, 1 << 30);
    });
    try {
      final data = await ref
          .read(apiClientProvider)
          .toggleContentLike(widget.type, widget.id);
      if (!mounted) return;
      setState(() => _busy = false);
      _apply(data);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _liked = previousLiked;
        _likes = previousLikes;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save like. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.metadata(context);
    final grey = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: _liked ? 'Unlike' : 'Like',
          child: IconButton(
            tooltip: _liked ? 'Unlike' : 'Like',
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            icon: Icon(
              _liked ? Icons.favorite : Icons.favorite_border,
              color: _liked ? const Color(0xFFE84D8A) : grey,
              size: 22,
            ),
            onPressed: _toggle,
          ),
        ),
        Text(formatEngagementCount(_likes), style: style),
        const SizedBox(width: 16),
        Icon(Icons.visibility_outlined, size: 20, color: grey),
        const SizedBox(width: 4),
        Semantics(
          label: 'Views: $_views',
          child: Text(formatEngagementCount(_views), style: style),
        ),
      ],
    );
  }
}
