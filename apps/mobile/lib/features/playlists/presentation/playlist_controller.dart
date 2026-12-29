import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/playlist.dart';

/// App-scoped playlist state. The provider is kept alive, so switching bottom-nav
/// destinations (or pushing the player route) never discards the user's playlist.
final playlistControllerProvider = Provider<PlaylistController>((ref) {
  final controller = PlaylistController();
  ref.onDispose(controller.dispose);
  return controller;
});

class PlaylistController {
  final StreamController<List<Playlist>> _controller =
      StreamController<List<Playlist>>.broadcast();

  // Monotonic suffix: rapid successive adds can share a microsecond
  // timestamp, and colliding track ids would corrupt reorder/remove.
  int _idCounter = 0;
  String _nextId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  List<Playlist> _playlists = [];
  List<Playlist> get playlists => List.unmodifiable(_playlists);
  Stream<List<Playlist>> get stream => _controller.stream;

  void _emit() {
    if (!_controller.isClosed) _controller.add(List.unmodifiable(_playlists));
  }

  Playlist create(String title) {
    final playlist = Playlist(id: _nextId(), title: title);
    _playlists = [..._playlists, playlist];
    _emit();
    return playlist;
  }

  void addTrack(String playlistId, String mediaId) {
    final index = _playlists.indexWhere((p) => p.id == playlistId);
    if (index < 0) return;
    final playlist = _playlists[index];
    if (playlist.tracks.any((t) => t.mediaId == mediaId)) return;

    final track = PlaylistTrack(
      id: _nextId(),
      mediaId: mediaId,
      position: playlist.tracks.length + 1,
    );
    _playlists = [..._playlists];
    _playlists[index] = playlist.copyWith(tracks: [...playlist.tracks, track]);
    _emit();
  }

  void removeTrack(String playlistId, String trackId) {
    final index = _playlists.indexWhere((p) => p.id == playlistId);
    if (index < 0) return;
    final playlist = _playlists[index];
    final remaining = playlist.tracks.where((t) => t.id != trackId).toList();
    final compacted = [
      for (var i = 0; i < remaining.length; i++)
        PlaylistTrack(
          id: remaining[i].id,
          mediaId: remaining[i].mediaId,
          position: i + 1,
        ),
    ];
    _playlists = [..._playlists];
    _playlists[index] = playlist.copyWith(tracks: compacted);
    _emit();
  }

  /// Applies an explicit order of track IDs, preserving the same objects.
  void reorder(String playlistId, List<String> orderedTrackIds) {
    final index = _playlists.indexWhere((p) => p.id == playlistId);
    if (index < 0) return;
    final playlist = _playlists[index];
    final byId = {for (final t in playlist.tracks) t.id: t};
    final reordered = [
      for (var i = 0; i < orderedTrackIds.length; i++)
        if (byId.containsKey(orderedTrackIds[i]))
          PlaylistTrack(
            id: byId[orderedTrackIds[i]]!.id,
            mediaId: byId[orderedTrackIds[i]]!.mediaId,
            position: i + 1,
          ),
    ];
    _playlists = [..._playlists];
    _playlists[index] = playlist.copyWith(tracks: reordered);
    _emit();
  }

  void dispose() => _controller.close();
}
