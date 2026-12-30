import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';

class FeedNavItem {
  const FeedNavItem({
    required this.key,
    required this.title,
    required this.icon,
    required this.color,
  });

  final String key;
  final String title;
  final IconData icon;
  final Color color;
}

class FeedDrawerLink {
  const FeedDrawerLink({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;
}

/// Feed app bar lifted-in design (MainNavigationBar): a 156dp collapsed bar with
/// horizontally scrolling circular nav items (profile first, then categories).
/// Dragging down flings it open to full height, revealing drawer links on the
/// left and the same nav items as a vertical list on the right.
class FeedAppBar extends StatefulWidget {
  const FeedAppBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.profileName,
    this.profileImageUrl,
    this.notifications = 0,
    this.drawerLinks = const [],
    this.onLogout,
    this.height = 156,
    this.opened,
    this.onOpenedChanged,
  });

  /// Category items excluding the profile/you item (which is rendered first).
  final List<FeedNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String profileName;
  final String? profileImageUrl;
  final int notifications;
  final List<FeedDrawerLink> drawerLinks;
  final VoidCallback? onLogout;
  final double height;

  /// Controlled open state. When null the bar manages its own drag-to-open
  /// state; when set (with [onOpenedChanged]) the parent owns it, so it can
  /// close the bar before navigating away.
  final bool? opened;
  final ValueChanged<bool>? onOpenedChanged;

  @override
  State<FeedAppBar> createState() => _FeedAppBarState();
}

class _FeedAppBarState extends State<FeedAppBar> {
  final ScrollController _scrollController = ScrollController();
  bool _internalOpened = false;

  bool get _opened => widget.opened ?? _internalOpened;

  void _setOpened(bool value) {
    if (widget.onOpenedChanged != null) {
      widget.onOpenedChanged!(value);
    } else {
      setState(() => _internalOpened = value);
    }
  }

  @override
  void didUpdateWidget(covariant FeedAppBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _scrollToSelected();
    }
  }

  void _scrollToSelected() {
    if (!_scrollController.hasClients) return;
    final target = (108.0 * (widget.selectedIndex - 1)).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.ease,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
      height: _opened ? screenHeight : widget.height,
      child: ClipRRect(
        borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(80)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            borderRadius: BorderRadius.only(bottomLeft: Radius.circular(80))
          ),
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity > 430 && !_opened) {
                _setOpened(true);
              } else if (velocity < -330 && _opened) {
                _setOpened(false);
              }
            },
            child: Padding(
              padding: EdgeInsets.only(top: t.spacingSm, left: 10),
              child: _opened
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _DrawerLinks(
                          links: widget.drawerLinks,
                          onLogout: widget.onLogout,
                          onLinkTap: () => _setOpened(false),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            padding: const EdgeInsets.only(left: 14, right: 44),
                            child: Column(
                              children: [
                                _profileItem(context, 56),
                                for (var i = 0; i < widget.items.length; i++)
                                  _navItem(context, widget.items[i], i + 1, 56),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : Padding(
                      // Push items toward the bar's bottom edge so no empty
                      // strip sits between the tabs and the feed below.
                      padding: const EdgeInsets.only(top: 32),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        controller: _scrollController,
                        child: Row(
                          children: [
                            _profileItem(context, 48),
                            for (var i = 0; i < widget.items.length; i++)
                              _navItem(context, widget.items[i], i + 1, 48),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileItem(BuildContext context, double size) {
    final selected = widget.selectedIndex == 0;
    final theme = Theme.of(context);
    return InkWell(
      onTap: () {
        if (_opened) _setOpened(false);
        widget.onSelected(0);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          children: [
            SizedBox(
              width: 52,
              height: 66,
              child: Stack(
                children: [
                  Positioned(
                    top: 8,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: selected
                              ? AppAccents.forTabIndex(0)
                              : Colors.transparent,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(50),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipOval(
                        child:
                            widget.profileImageUrl != null &&
                                widget.profileImageUrl!.isNotEmpty
                            ? Image.network(
                                widget.profileImageUrl!,
                                height: 48,
                                width: 48,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stack) =>
                                    _initialAvatar(context, widget.profileName),
                              )
                            : _initialAvatar(context, widget.profileName),
                      ),
                    ),
                  ),
                  if (widget.notifications > 0)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        height: 24,
                        width: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(40),
                          color: AppAccents.forTabIndex(0),
                        ),
                        child: Text(
                          '${widget.notifications}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              'YOU',
              style: TextStyle(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _initialAvatar(BuildContext context, String name) => Container(
    width: 48,
    height: 48,
    color: Theme.of(context).colorScheme.primaryContainer,
    alignment: Alignment.center,
    child: Text(
      name.isEmpty ? '?' : name[0].toUpperCase(),
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    ),
  );

  Widget _navItem(
    BuildContext context,
    FeedNavItem item,
    int index,
    double size,
  ) {
    final selected = widget.selectedIndex == index;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        if (_opened) _setOpened(false);
        widget.onSelected(index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected
                      ? item.color
                      : theme.colorScheme.outlineVariant,
                  width: selected ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Icon(
                item.icon,
                size: size / 2,
                color: selected
                    ? (isDark ? Colors.white : const Color(0xFF352641))
                    : const Color(0xFF9AA6AC),
              ),
            ),
            SizedBox(height: size / 6),
            Text(
              item.title.toUpperCase(),
              style: TextStyle(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerLinks extends StatelessWidget {
  const _DrawerLinks({required this.links, this.onLogout, this.onLinkTap});

  final List<FeedDrawerLink> links;
  final VoidCallback? onLogout;

  /// Called before any link fires so the expanded bar closes first.
  final VoidCallback? onLinkTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 120, left: 16, bottom: 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final link in links)
            _DrawerLink(
              title: link.title,
              icon: link.icon,
              onTap: () {
                onLinkTap?.call();
                link.onTap();
              },
            ),
          if (onLogout != null)
            _DrawerLink(
              title: 'Logout',
              icon: Icons.logout_outlined,
              onTap: () {
                onLinkTap?.call();
                onLogout!();
              },
            ),
        ],
      ),
    );
  }
}

class _DrawerLink extends StatelessWidget {
  const _DrawerLink({required this.title, required this.icon, this.onTap});

  final String title;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.only(left: 0, top: 9, bottom: 9, right: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isDark ? const Color(0x99FFFFFF) : const Color(0xFF817889),
            ),
            const SizedBox(width: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                color: isDark ? Colors.white : const Color(0xFF241332),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
