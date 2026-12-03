class PlaylistTrack {
  final String id;
  final String mediaId;
  final int position;

  const PlaylistTrack({
    required this.id,
    required this.mediaId,
    required this.position,
  });
}

class Playlist {
  final String id;
  final String title;
  final List<PlaylistTrack> tracks;

  const Playlist({
    required this.id,
    required this.title,
    this.tracks = const [],
  });

  Playlist copyWith({String? id, String? title, List<PlaylistTrack>? tracks}) =>
      Playlist(
        id: id ?? this.id,
        title: title ?? this.title,
        tracks: tracks ?? this.tracks,
      );

  List<String> get orderedMediaIds {
    final ordered = [...tracks]
      ..sort((a, b) => a.position.compareTo(b.position));
    return ordered.map((t) => t.mediaId).toList();
  }
}
