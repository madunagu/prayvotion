import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_tokens.dart';

/// Reusable iOS-conventional presentation widgets. Platform semantic colors,
/// centrally managed tokens, accessible targets, explicit states.

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.heroTag,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final card = Container(
      padding: padding ?? EdgeInsets.all(t.spacingMd),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(t.cardRadius),
        boxShadow: Theme.of(context).brightness == Brightness.light
            ? t.cardShadow
            : null,
      ),
      child: child,
    );

    Widget result = card;
    if (heroTag != null) {
      result = Hero(tag: heroTag!, child: result);
    }
    if (onTap != null) {
      result = Semantics(
        button: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(t.cardRadius),
            onTap: onTap,
            child: result,
          ),
        ),
      );
    }
    return result;
  }
}

class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        height: t.tileMinHeight,
        child: Material(
          color: Theme.of(context).colorScheme.primary,
          borderRadius: BorderRadius.circular(t.buttonRadius),
          child: InkWell(
            borderRadius: BorderRadius.circular(t.buttonRadius),
            onTap: onPressed,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: AppTextStyles.button(
                      context,
                    ).copyWith(color: Theme.of(context).colorScheme.onPrimary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.spacingSm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTextStyles.section(context))),
          ?action,
        ],
      ),
    );
  }
}

/// Explicit loading / empty / error / offline / retry states (plan §2.3, §5.11).
class AppAsyncState extends StatelessWidget {
  const AppAsyncState({
    super.key,
    required this.status,
    required this.error,
    required this.onRetry,
    this.emptyMessage = 'Nothing here yet.',
  });

  /// idle | loading | success | error | offline
  final String status;
  final String error;
  final VoidCallback onRetry;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return AnimatedSwitcher(
      duration: t.medium,
      switchInCurve: t.curve,
      child: switch (status) {
        'loading' => Center(
          key: const ValueKey('loading'),
          child: CircularProgressIndicator.adaptive(),
        ),
        'error' || 'offline' => Center(
          key: ValueKey('error-$status'),
          child: Padding(
            padding: EdgeInsets.all(t.spacingLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  status == 'offline'
                      ? CupertinoIcons.wifi_slash
                      : CupertinoIcons.exclamationmark_circle,
                ),
                SizedBox(height: t.spacingSm),
                Text(
                  error.isEmpty ? 'Something went wrong.' : error,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: t.spacingSm),
                CupertinoButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
        'success' => Center(
          key: const ValueKey('empty'),
          child: Text(emptyMessage),
        ),
        _ => const SizedBox.shrink(key: ValueKey('idle')),
      },
    );
  }
}

/// iOS-style segmented control with semantic labels and min 44dp targets.
class AppSegmentedControl<T extends Object> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<T> values;
  final List<String> labels;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sections',
      child: CupertinoSegmentedControl<T>(
        groupValue: selected,
        onValueChanged: onChanged,
        children: {
          for (var i = 0; i < values.length; i++)
            values[i]: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(labels[i], style: AppTextStyles.body(context)),
            ),
        },
      ),
    );
  }
}

/// List row with a leading icon/avatar, title/subtitle and optional trailing.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.heroTag,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    // Material-safe on both Material and Cupertino pages: always provide a
    // Material surface instead of ListTile (which requires one implicitly).
    Widget row = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: t.tileMinHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: t.spacingMd,
              vertical: t.spacingSm,
            ),
            child: Row(
              children: [
                ?leading,
                if (leading != null) SizedBox(width: t.spacingSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.body(context),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppTextStyles.metadata(context),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
    if (heroTag != null) row = Hero(tag: heroTag!, child: row);
    return row;
  }
}
