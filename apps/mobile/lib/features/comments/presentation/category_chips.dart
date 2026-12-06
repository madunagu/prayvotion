import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';

/// Category chips for media/events, hydrated from the public categories endpoint.
class CategoryChips extends ConsumerStatefulWidget {
  const CategoryChips({super.key, required this.type, required this.id});

  final String type;
  final String id;

  @override
  ConsumerState<CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends ConsumerState<CategoryChips> {
  List<dynamic> _categories = const [];

  @override
  void initState() {
    super.initState();
    ref
        .read(apiClientProvider)
        .categories(widget.type, widget.id)
        .then((data) {
          if (mounted) setState(() => _categories = data);
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    if (_categories.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: t.spacingSm,
      children: [
        for (final raw in _categories)
          Chip(
            label: Text((raw is Map ? raw['name'] : raw).toString()),
            avatar: const Icon(Icons.label_outline, size: 16),
          ),
      ],
    );
  }
}
