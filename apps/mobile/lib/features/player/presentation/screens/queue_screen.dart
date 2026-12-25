import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';

/// Full Now Playing list — the hand-off target when a pull-down at the top of
/// Now Playing goes past the contextual queue peek sheet (design language §3).
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playbackStateProvider).value;
    final queue = state?.queue ?? const <MediaPlaybackItem>[];
    final current = state?.currentIndex ?? -1;
    final controller = ref.read(playbackControllerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF190B20),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 140,
            collapsedHeight: 64,
            backgroundColor: const Color(0xFF24102D),
            foregroundColor: const Color(0xFFFFF8FF),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28)),
            ),
            leading: IconButton(
              icon: const Icon(CupertinoIcons.chevron_left),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 72, bottom: 16),
              title: const Text(
                'Now Playing List',
                style: TextStyle(
                  color: Color(0xFFFFF8FF),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF54264F), Color(0xFF24102D)],
                  ),
                ),
              ),
            ),
          ),
          if (queue.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'Your queue is empty.',
                  style: TextStyle(color: Color(0xFF9B879F)),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: queue.length,
              itemBuilder: (context, index) {
                final track = queue[index];
                final active = index == current;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF54264F),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                  title: Text(
                    track.title,
                    style: TextStyle(
                      color: active
                          ? const Color(0xFFE98BD8)
                          : const Color(0xFFFFF8FF),
                      fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  subtitle: Text(
                    track.artistNames.join(', '),
                    style: const TextStyle(color: Color(0xFF9B879F)),
                  ),
                  trailing: active
                      ? const Icon(
                          CupertinoIcons.equal,
                          color: Color(0xFFE98BD8),
                        )
                      : const Icon(
                          CupertinoIcons.play_circle,
                          color: Color(0xFF9B879F),
                        ),
                  onTap: () {
                    controller.playIndex(index);
                    context.pop();
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}
