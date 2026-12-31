import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/downloads/download_providers.dart';
import '../../../../core/downloads/download_record.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/widgets/main_app_bar.dart';
import '../../../../core/playback/playback_actions.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int _tab = 0; // 0 playlists, 1 downloads, 2 liked, 3 history
  List<DownloadRecord> _downloads = const [];
  int _downloadBytes = 0;
  late final PageController _pageController = PageController(initialPage: _tab);
  static const _tabs = ['Playlists', 'Downloads', 'Liked', 'History'];

  @override
  void initState() {
    super.initState();
    // Downloads are local (file-backed store) — no network, no tab spin.
    _loadDownloads();
    ref.read(tabPrefetchProvider).prefetch();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadDownloads() async {
    final manager = ref.read(downloadManagerProvider);
    final records = await manager.restoredRecords();
    final bytes = await manager.totalBytes();
    if (mounted) {
      setState(() {
        _downloads = records;
        _downloadBytes = bytes;
      });
    }
  }

  Future<void> _deleteDownload(DownloadRecord record) async {
    await ref.read(downloadManagerProvider).cancel(record);
    await _loadDownloads();
  }

  void _selectTab(int index) {
    setState(() => _tab = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefetch = ref.read(tabPrefetchProvider);

    return ValueListenableBuilder<TabPrefetchData>(
      valueListenable: prefetch.notifier,
      builder: (context, data, _) {
        return NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            MainSliverAppBar(
              title: 'Library',
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => prefetch.prefetch(force: true),
                child: const Icon(CupertinoIcons.refresh),
              ),
              tabs: _tabs,
              selectedTabIndex: _tab,
              onTabSelected: _selectTab,
              version: _tab,
            ),
          ],
          body: !data.loaded
              ? const Center(child: CircularProgressIndicator.adaptive())
              : PageView(
                  controller: _pageController,
                  onPageChanged: (index) => setState(() => _tab = index),
                  children: [
                    _buildItemsPage(context, data, 0),
                    _buildDownloadsPage(context),
                    _buildItemsPage(context, data, 2),
                    _buildItemsPage(context, data, 3),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildDownloadsPage(BuildContext context) {
    if (_downloads.isEmpty) return _emptyMessage(context, 1);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens(context).spacingMd),
          child: Text(
            'Storage used by downloads: $_downloadBytes bytes',
            style: AppTextStyles.metadata(context),
          ),
        ),
        for (final record in _downloads)
          AppListRow(
            title: record.mediaId,
            subtitle:
                '${record.mode.name} · ${record.status.name} · '
                '${record.bytesReceived}/${record.totalBytes} bytes'
                '${record.lastError != null ? ' · ${record.lastError}' : ''}',
            leading: Icon(
              record.isCompleted
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.arrow_down_circle,
            ),
            trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => _deleteDownload(record),
              child: const Icon(CupertinoIcons.trash),
            ),
            onTap: record.isCompleted
                ? () => context.push('/media/${record.mediaId}')
                : null,
          ),
      ],
    );
  }

  Widget _buildItemsPage(BuildContext context, TabPrefetchData data, int tab) {
    final items = switch (tab) {
      0 => data.playlists,
      2 => data.likes,
      3 => data.history,
      _ => const [],
    };
    if (items.isEmpty) return _emptyMessage(context, tab);
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index] as Map;
        final id = item['id']?.toString();
        final mediaId = item['media_id']?.toString() ?? id;
        return AppListRow(
          title:
              item['title']?.toString() ??
              item['media_id']?.toString() ??
              'Untitled',
          subtitle: tab == 0
              ? '${item['items']?.length ?? 0} tracks'
              : tab == 3
              ? 'played ${item['played_at'] ?? ''}'
              : item['reasons']?.toString() ?? '',
          leading: Icon(
            tab == 0
                ? CupertinoIcons.music_note_list
                : tab == 2
                ? CupertinoIcons.heart_fill
                : CupertinoIcons.clock,
          ),
          onTap: mediaId != null || id != null
              ? () async {
                  if (tab == 0 && id != null) {
                    context.push('/playlists/$id');
                    return;
                  }
                  if (mediaId != null) {
                    await playMedia(context, ref, {'id': mediaId, 'title': item['title']?.toString() ?? item['media_id']?.toString() ?? 'Untitled'});
                  }
                }
              : null,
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
