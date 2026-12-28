import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/main_app_bar.dart';

const _roles = ['All', 'Worship', 'Preaching', 'Prophetic'];

class MinistersScreen extends ConsumerStatefulWidget {
  const MinistersScreen({super.key});

  @override
  ConsumerState<MinistersScreen> createState() => _MinistersScreenState();
}

class _MinistersScreenState extends ConsumerState<MinistersScreen> {
  final _query = TextEditingController();
  String _role = 'All';

  @override
  void initState() {
    super.initState();
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final term = _query.text.trim().toLowerCase();
        final items = data.ministers.where((raw) {
          if (raw is! Map) return false;
          final name = (raw['name'] ?? '').toString().toLowerCase();
          final aliases =
              (raw['aliases'] as List?)
                  ?.map((e) => e.toString().toLowerCase())
                  .join(' ') ??
              '';
          final matchesTerm =
              term.isEmpty || name.contains(term) || aliases.contains(term);
          final matchesRole =
              _role == 'All' || name.contains(_role.toLowerCase());
          return matchesTerm && matchesRole;
        }).toList();

        return CustomScrollView(
          slivers: [
            const MainSliverAppBar(title: 'Ministers'),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
              sliver: SliverToBoxAdapter(
                child: CupertinoSearchTextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  placeholder: 'Search ministers',
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(
                vertical: t.spacingSm,
                horizontal: t.spacingMd,
              ),
              sliver: SliverToBoxAdapter(
                child: Wrap(
                  spacing: 8,
                  children: _roles
                      .map(
                        (role) => FilterChip(
                          label: Text(role),
                          selected: _role == role,
                          onSelected: (_) => setState(() => _role = role),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            if (!data.loaded)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator.adaptive()),
              )
            else if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      term.isEmpty && _role == 'All'
                          ? 'No ministers found.'
                          : 'No matching ministers.',
                      style: AppTextStyles.metadata(context),
                    ),
                  ),
                ),
              )
            else
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index] as Map;
                  return AppListRow(
                    title: item['name']?.toString() ?? 'Unnamed',
                    subtitle: (item['aliases'] as List?)?.join(', ') ?? '',
                    heroTag: 'minister-${item['id']}',
                    onTap: () => context.push('/ministers/${item['id'] ?? ''}'),
                    leading: CircleAvatar(
                      child: Text((item['name']?.toString() ?? '?')[0]),
                    ),
                    trailing: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => ref
                          .read(apiClientProvider)
                          .follow('artists', item['id'].toString())
                          .catchError((_) {}),
                      child: const Icon(CupertinoIcons.add_circled),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
