import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/curved_feed_card.dart';
import '../../../../core/widgets/front_to_back_sliver_list.dart';
import '../../../../core/widgets/main_app_bar.dart';

class MinistersScreen extends ConsumerStatefulWidget {
  const MinistersScreen({super.key});

  @override
  ConsumerState<MinistersScreen> createState() => _MinistersScreenState();
}

class _MinistersScreenState extends ConsumerState<MinistersScreen> {
  final _query = TextEditingController();
  final _focusNode = FocusNode();
  String _role = 'All';
  static const _roles = ['All', 'Ministers', 'Singers', 'Preachers'];

  @override
  void initState() {
    super.initState();
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  void dispose() {
    _query.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _matchesRole(Map item) {
    if (_role == 'All') return true;
    final role = (item['role'] ?? item['kind'] ?? item['category'] ?? '')
        .toString()
        .toLowerCase();
    final name = (item['name'] ?? '').toString().toLowerCase();
    final aliases = (item['aliases'] as List?)
            ?.map((e) => e.toString().toLowerCase())
            .join(' ') ??
        '';
    final haystack = '$role $name $aliases';
    switch (_role) {
      case 'Singers':
        return haystack.contains('sing') ||
            haystack.contains('worship') ||
            haystack.contains('music');
      case 'Preachers':
        return haystack.contains('preach') ||
            haystack.contains('teach') ||
            haystack.contains('prophet');
      case 'Ministers':
        return haystack.contains('minister') ||
            (!haystack.contains('sing') &&
                !haystack.contains('preach') &&
                !haystack.contains('teach'));
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final term = _query.text.trim().toLowerCase();
        final items = data.ministers.where((raw) {
          if (raw is! Map) return false;
          final name = (raw['name'] ?? '').toString().toLowerCase();
          final aliases = (raw['aliases'] as List?)
                  ?.map((e) => e.toString().toLowerCase())
                  .join(' ') ??
              '';
          final matchesTerm =
              term.isEmpty || name.contains(term) || aliases.contains(term);
          return matchesTerm && _matchesRole(raw);
        }).toList();

        final roleIndex = _roles.indexOf(_role).clamp(0, _roles.length - 1);

        return CustomScrollView(
          slivers: [
            MainSliverAppBar(
              title: 'Ministers',
              titleWidget: TextField(
                controller: _query,
                focusNode: _focusNode,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Ministers',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  filled: false,
                ),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                  letterSpacing: -0.42,
                  fontFamily: 'Montserrat',
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              trailing: IconButton(
                tooltip: 'Search',
                onPressed: _focusNode.requestFocus,
                icon: const Icon(Icons.search, size: 28, color: Color(0xFF757575)),
              ),
              tabs: _roles,
              selectedTabIndex: roleIndex,
              onTabSelected: (index) => setState(() => _role = _roles[index]),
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
              FrontToBackSliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final item = items[index] as Map;
                  final name = item['name']?.toString() ?? 'Unnamed';
                  final aliases = (item['aliases'] as List?)?.join(', ') ?? '';
                  final imageUrl = (item['image_url'] ??
                          item['avatar_url'] ??
                          item['thumbnail_url'] ??
                          item['photo_url'] ??
                          '')
                      .toString();
                  final color = AppAccents.forId(item['id']?.toString() ?? name);

                  final card = CurvedFeedCard(
                    isFirst: index == 0,
                    height: 240,
                    color: color,
                    backgroundImageUrl: imageUrl.isEmpty ? null : imageUrl,
                    onTap: () => context.push('/ministers/${item['id'] ?? ''}'),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                  color: Colors.white,
                                  fontFamily: 'Montserrat',
                                ),
                              ),
                              if (aliases.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  aliases,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xD9FFFFFF),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Text(
                                _role == 'All' ? 'Minister' : _role,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xD9FFFFFF),
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(right: 20, bottom: 24),
                          child: CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => ref
                                .read(apiClientProvider)
                                .follow('artists', item['id'].toString())
                                .catchError((_) {}),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white70),
                              ),
                              child: const Icon(
                                CupertinoIcons.add,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  final isLast = index == items.length - 1;
                  if (isLast) {
                    return Padding(padding: const EdgeInsets.only(bottom: 24), child: card);
                  }
                  return Align(
                    alignment: Alignment.topCenter,
                    heightFactor: (240 - 60) / 240,
                    child: card,
                  );
                }, childCount: items.length),
              ),
          ],
        );
      },
    );
  }
}
