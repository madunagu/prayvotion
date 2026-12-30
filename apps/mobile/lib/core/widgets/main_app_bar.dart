import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';

/// The main app bar, lifted from the reference design: curved lined header
/// with a leading row (menu/back + trailing), an avatar + large title +
/// optional subtitle row, and an optional pill tab bar (purple indicator,
/// uppercase labels). Used as a pinned sliver across top-level screens;
/// the Home feed keeps its draggable circular-tab bar.
class MainSliverAppBar extends StatelessWidget {
  const MainSliverAppBar({
    super.key,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.imageUrl,
    this.avatarName,
    this.trailing,
    this.leading,
    this.onBack,
    this.onMenuTap,
    this.tabs = const [],
    this.selectedTabIndex = 0,
    this.onTabSelected,
    this.tabController,
    this.version = 0,
  });

  final String title;

  /// When provided, rendered in place of the title [Text] (e.g. a search field).
  final Widget? titleWidget;
  final String? subtitle;
  final String? imageUrl;

  /// Fallback initials avatar when [imageUrl] is absent.
  final String? avatarName;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onBack;
  final VoidCallback? onMenuTap;
  final List<String> tabs;
  final int selectedTabIndex;
  final ValueChanged<int>? onTabSelected;
  final TabController? tabController;

  /// Bump when header content changes so the delegate rebuilds.
  final int version;

  bool get _hasAvatar =>
      (imageUrl != null && imageUrl!.isNotEmpty) ||
      (avatarName != null && avatarName!.isNotEmpty);

  double get _height {
    final titleBlock = (subtitle != null && subtitle!.isNotEmpty)
        ? 83.0 // two-line title + subtitle
        : 60.0; // two-line title
    final tabsBlock = tabs.isNotEmpty
        ? 57.0
        : 20.0; // 25 pad + 32 bar, or spacer
    return 8 + 12 + 44 + 4 + titleBlock + tabsBlock;
  }

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _MainAppBarDelegate(
        height: _height,
        version: version,
        builder: (context) => _buildBar(context),
      ),
    );
  }

  Widget _buildBar(BuildContext context) {
    final t = tokens(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.black : const Color(0xFFE7E4E9);

    return ClipRRect(
      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(80)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.only(bottomLeft: Radius.circular(80)),
          border: Border(
            left: BorderSide(color: borderColor),
            bottom: BorderSide(color: borderColor),
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, t.spacingSm, 30, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    leading ?? _buildLeading(context),
                    const Spacer(),
                    trailing ?? const SizedBox.shrink(),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_hasAvatar) ...[
                      _avatar(context),
                      const SizedBox(width: 16),
                    ] else
                      const SizedBox(width: 16),
                    if (!_hasAvatar) const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleWidget ??
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                  letterSpacing: -0.42,
                                  fontFamily: 'Montserrat',
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                          if (subtitle != null && subtitle!.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                subtitle!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0x7A706279),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (tabs.isNotEmpty && tabController != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 25),
                              child: SizedBox(
                                height: 32,
                                child: TabBar(
                                  isScrollable: true,
                                  controller: tabController,
                                  tabAlignment: TabAlignment.start,
                                  indicator: BoxDecoration(
                                    borderRadius: BorderRadius.circular(40),
                                    color: const Color(0xFF8A56AC),
                                  ),
                                  labelPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  labelStyle: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontFamily: 'Montserrat',
                                    fontSize: 12,
                                  ),
                                  labelColor: Colors.white,
                                  unselectedLabelColor: const Color(0xFF998FA2),
                                  dividerColor: Colors.transparent,
                                  tabs: [
                                    for (final label in tabs)
                                      Tab(
                                        text: label.toUpperCase(),
                                        height: 32,
                                      ),
                                  ],
                                ),
                              ),
                            )
                          else if (tabs.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 25),
                              child: SizedBox(
                                height: 32,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < tabs.length; i++)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            right: i == tabs.length - 1 ? 0 : 8,
                                          ),
                                          child: _pill(
                                            context,
                                            tabs[i],
                                            selected: i == selectedTabIndex,
                                            onTap: () => onTabSelected?.call(i),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(
    BuildContext context,
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            color: selected ? const Color(0xFF8A56AC) : Colors.transparent,
          ),
          child: Text(
            label.toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontFamily: 'Montserrat',
              fontSize: 12,
              color: selected ? Colors.white : const Color(0xFF998FA2),
            ),
          ),
        ),
      ),
    );
  }

  Widget _avatar(BuildContext context) {
    final name = avatarName ?? '';
    final initials = name.isEmpty
        ? '?'
        : name
              .trim()
              .split(RegExp(r'\s+'))
              .where((part) => part.isNotEmpty)
              .take(2)
              .map((part) => part[0].toUpperCase())
              .join();
    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF8A56AC), width: 2),
      ),
      padding: const EdgeInsets.all(2),
      child: ClipOval(
        child: imageUrl != null && imageUrl!.isNotEmpty
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) =>
                    _initialsAvatar(context, initials),
              )
            : _initialsAvatar(context, initials),
      ),
    );
  }

  Widget _initialsAvatar(BuildContext context, String initials) => Container(
    color: Theme.of(context).colorScheme.primaryContainer,
    alignment: Alignment.center,
    child: Text(
      initials,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.onPrimaryContainer,
      ),
    ),
  );

  Widget _buildLeading(BuildContext context) {
    final VoidCallback? tap = onBack ?? onMenuTap;
    if (tap == null) return const SizedBox(height: 44, width: 44);
    return GestureDetector(
      onTap: tap,
      child: SizedBox(
        height: 44,
        width: 44,
        child: Icon(
          onBack != null ? Icons.arrow_back : Icons.menu,
          size: 30,
          color: const Color(0xFF757575),
        ),
      ),
    );
  }
}

class _MainAppBarDelegate extends SliverPersistentHeaderDelegate {
  const _MainAppBarDelegate({
    required this.height,
    required this.version,
    required this.builder,
  });

  final double height;
  final int version;
  final WidgetBuilder builder;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => builder(context);

  @override
  bool shouldRebuild(covariant _MainAppBarDelegate oldDelegate) =>
      height != oldDelegate.height || version != oldDelegate.version;
}
