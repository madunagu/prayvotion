import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/downloads/download_providers.dart';
import '../../../../core/downloads/download_record.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_widgets.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int _tab = 0; // 0 playlists, 1 downloads, 2 liked, 3 history
  List<DownloadRecord> _downloads = const [];
  static const _tabs = ['Playlists', 'Downloads', 'Liked', 'History'];

  @override
  void initState() {
    super.initState();
    // Downloads are a local in-memory store — no network, so no tab-entry spin.
    ref.read(downloadManagerProvider).restoredRecords().then((records) {
      if (mounted) setState(() => _downloads = records);
    });
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        final items = switch (_tab) {
          0 => data.playlists,
          2 => data.likes,
          3 => data.history,
          _ => const [],
        };
        final empty = _tab == 1 ? _downloads.isEmpty : items.isEmpty;

        return CustomScrollView(
          slivers: [
            CupertinoSliverNavigationBar(
              largeTitle: const Text('Library'),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => prefetch.prefetch(force: true),
                child: const Icon(CupertinoIcons.refresh),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: t.spacingMd),
              sliver: SliverToBoxAdapter(
                child: AppSegmentedControl<int>(
                  values: const [0, 1, 2, 3],
                  labels: _tabs,
                  selected: _tab,
                  onChanged: (index) => setState(() => _tab = index),
                ),
              ),
            ),
            if (!data.loaded)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator.adaptive()),
              )
            else if (empty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _emptyMessage(context, _tab),
              )
            else if (_tab == 1)
              SliverList.builder(
                itemCount: _downloads.length,
                itemBuilder: (context, index) {
                  final record = _downloads[index];
                  return AppListRow(
                    title: record.mediaId,
                    subtitle:
                        '${record.mode.name} · ${record.status.name} · ${record.bytesReceived}/${record.totalBytes}',
                    leading: Icon(
                      record.isCompleted
                          ? CupertinoIcons.check_mark_circled
                          : CupertinoIcons.arrow_down_circle,
                    ),
                  );
                },
              )
            else
              SliverList.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index] as Map;
                  final id = item['id']?.toString();
                  final mediaId = item['media_id']?.toString() ?? id;
                  final target = _tab == 0 && id != null
                      ? '/playlists/$id'
                      : '/media/$mediaId';
                  return AppListRow(
                    title:
                        item['title']?.toString() ??
                        item['media_id']?.toString() ??
                        'Untitled',
                    subtitle: _tab == 0
                        ? '${item['items']?.length ?? 0} tracks'
                        : _tab == 3
                        ? 'played ${item['played_at'] ?? ''}'
                        : item['reasons']?.toString() ?? '',
                    leading: Icon(
                      _tab == 0
                          ? CupertinoIcons.music_note_list
                          : _tab == 2
                          ? CupertinoIcons.heart_fill
                          : CupertinoIcons.clock,
                    ),
                    onTap: mediaId != null || id != null
                        ? () => context.push(target)
                        : null,
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _emptyMessage(BuildContext context, int tab) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(switch (tab) {
          0 => 'No playlists yet.',
          1 => 'No downloads yet.',
          2 => 'No liked media yet.',
          _ => 'No listening history yet.',
        }, style: AppTextStyles.metadata(context)),
      ),
    );
  }
}
