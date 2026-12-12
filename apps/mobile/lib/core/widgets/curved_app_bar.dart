import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';

/// Reusable pinned app bar: large title, optional trailing action, and an
/// optional tab row. The bottom-left corner is curved (28dp by default) so
/// screens share one consistent header treatment.
class CurvedSliverAppBar extends StatelessWidget {
  const CurvedSliverAppBar({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
    this.bottom,
    this.accentColor,
    this.cornerRadius = 28,
    this.version = 0,
  });

  final String title;
  final Widget? leading;
  final Widget? trailing;

  /// Optional second row (for example category tabs). Keep it lightweight.
  final Widget? bottom;
  final Color? accentColor;
  final double cornerRadius;

  /// Bump whenever header content (selected tab, title, accent) changes so the
  /// persistent-header delegate rebuilds instead of reusing a stale snapshot.
  final int version;

  double get _height => bottom == null ? 96 : 152;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final accent = accentColor ?? Theme.of(context).colorScheme.primary;

    return SliverPersistentHeader(
      pinned: true,
      delegate: _CurvedAppBarDelegate(
        minHeight: _height,
        maxHeight: _height,
        version: version,
        builder: (context) => ClipRRect(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(cornerRadius),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  t.spacingMd,
                  t.spacingSm,
                  t.spacingMd,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ?leading,
                        Expanded(
                          child: Text(
                            title,
                            style: AppTextStyles.display(context),
                          ),
                        ),
                        ?trailing,
                      ],
                    ),
                    if (bottom != null) ...[
                      SizedBox(height: t.spacingSm),
                      bottom!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CurvedAppBarDelegate extends SliverPersistentHeaderDelegate {
  const _CurvedAppBarDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.builder,
    required this.version,
  });

  final double minHeight;
  final double maxHeight;
  final WidgetBuilder builder;
  final int version;

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => builder(context);

  @override
  bool shouldRebuild(covariant _CurvedAppBarDelegate oldDelegate) =>
      minHeight != oldDelegate.minHeight ||
      maxHeight != oldDelegate.maxHeight ||
      version != oldDelegate.version;
}
