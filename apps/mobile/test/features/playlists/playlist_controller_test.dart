import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/features/playlists/presentation/playlist_controller.dart';

void main() {
  test('create, add, remove and reorder keep tracks ordered', () {
    final controller = PlaylistController();
    final playlist = controller.create('Favorites');

    controller.addTrack(playlist.id, 'a');
    controller.addTrack(playlist.id, 'b');
    controller.addTrack(playlist.id, 'c');
    controller.addTrack(playlist.id, 'a'); // duplicate ignored
    expect(controller.playlists.single.orderedMediaIds, ['a', 'b', 'c']);

    final ids = controller.playlists.single.tracks.map((t) => t.id).toList();
    controller.reorder(playlist.id, [ids[2], ids[0], ids[1]]);
    expect(controller.playlists.single.orderedMediaIds, ['c', 'a', 'b']);

    controller.removeTrack(playlist.id, ids[0]);
    expect(controller.playlists.single.orderedMediaIds, ['c', 'b']);
    expect(controller.playlists.single.tracks.map((t) => t.position), [1, 2]);
    controller.dispose();
  });

  test('playlist state survives navigation via the app-scoped provider', () {
    final container = ProviderContainer();
    final controller = container.read(playlistControllerProvider);
    final playlist = controller.create('Saved');
    controller.addTrack(playlist.id, 'media-1');

    // Simulate navigating away and back: reading the provider again yields the
    // same controller instance with its state intact.
    final afterNavigation = container.read(playlistControllerProvider);
    expect(identical(controller, afterNavigation), isTrue);
    expect(afterNavigation.playlists.single.orderedMediaIds, ['media-1']);

    container.dispose();
  });
}
