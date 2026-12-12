import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../core/api/api_providers.dart';
import '../../../../core/navigation/tab_prefetch.dart';
import '../../../../core/downloads/download_providers.dart';
import '../../../../core/downloads/download_record.dart';
import '../../../../core/widgets/app_widgets.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  int _tab = 0; // 0 playlists, 1 downloads, 2 liked, 3 history
  List<dynamic> _items = const [];
  List<DownloadRecord> _downloads = const [];
  String _status = 'idle';
  String _error = '';
  static const _tabs = ['Playlists', 'Downloads', 'Liked', 'History'];

  @override
  void initState() {
    super.initState();
    final cached = ref.read(tabPrefetchProvider).data;
    if (cached.loaded &&
        (cached.playlists.isNotEmpty ||
            cached.likes.isNotEmpty ||
            cached.history.isNotEmpty)) {
      setState(() {
        _items = switch (_tab) {
          0 => cached.playlists,
          2 => cached.likes,
          3 => cached.history,
          _ => const [],
        };
        _status = 'success';
      });
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _status = 'loading';
      _error = '';
    });
    try {
      final api = ref.read(apiClientProvider);
      final List<dynamic> data;
      switch (_tab) {
        case 0:
          data = await api.playlists();
        case 1:
          _downloads = await ref
              .read(downloadManagerProvider)
              .restoredRecords();
          data = const [];
        case 2:
          data = await api.likes();
        case 3:
          data = await api.history();
        default:
          data = const [];
      }
      if (mounted) {
        setState(() {
          _items = data;
          _status = 'success';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = error.toString().contains('Cannot reach')
              ? 'offline'
              : 'error';
          _error = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = tokens(context);
    return CustomScrollView(
      slivers: [
        const CupertinoSliverNavigationBar(largeTitle: Text('Library')),
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: t.spacingMd,
            vertical: t.spacingSm,
          ),
          sliver: SliverToBoxAdapter(
            child: AppSegmentedControl<int>(
              values: const [0, 1, 2, 3],
              labels: _tabs,
              selected: _tab,
              onChanged: (index) {
                setState(() => _tab = index);
                _load();
              },
            ),
          ),
        ),
        if (_status != 'success' || (_tab != 1 && _items.isEmpty))
          SliverFillRemaining(
            hasScrollBody: false,
            child: AppAsyncState(
              status: _status,
              error: _error,
              onRetry: _load,
              emptyMessage: 'Nothing here yet.',
            ),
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
            itemCount: _items.length,
            itemBuilder: (context, index) {
              final item = _items[index] as Map;
              final mediaId = item['media_id']?.toString();
              return AppListRow(
                title:
                    item['title']?.toString() ??
                    item['media_id']?.toString() ??
                    'Untitled',
                subtitle: _tab == 3
                    ? 'played ${item['played_at'] ?? ''}'
                    : item['reasons']?.toString() ?? '',
                heroTag: 'library-${mediaId ?? index}',
                onTap: mediaId != null
                    ? () => context.push('/media/$mediaId')
                    : null,
              );
            },
          ),
      ],
    );
  }
}
