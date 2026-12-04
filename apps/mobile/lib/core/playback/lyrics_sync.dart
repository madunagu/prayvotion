/// A timestamped transcript lyric/speech segment.
class LyricSegment {
  final int startMs;
  final int endMs;
  final String text;
  final String source; // 'transcript' | 'lyric' etc.

  const LyricSegment({
    required this.startMs,
    required this.endMs,
    required this.text,
    required this.source,
  });
}

/// Efficient active-segment lookup: binary search over ordered start times rather
/// than scanning every segment on each playback tick (plan §5.5).
final class LyricsSync {
  LyricsSync._(this._segments);

  final List<LyricSegment> _segments;

  factory LyricsSync.from(List<LyricSegment> segments) {
    final ordered = [...segments]
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    return LyricsSync._(ordered);
  }

  /// Index of the active segment at [positionMs], or -1 before the first segment.
  int activeIndexAt(int positionMs) {
    if (_segments.isEmpty) return -1;

    var low = 0;
    var high = _segments.length - 1;
    var candidate = -1;

    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      if (_segments[mid].startMs <= positionMs) {
        candidate = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }

    if (candidate >= 0 && positionMs < _segments[candidate].endMs) {
      return candidate;
    }
    return candidate >= 0 ? candidate : -1;
  }

  /// Up to [radius] lines before and after the active line for the lyrics view.
  List<LyricSegment> windowAt(int positionMs, {int radius = 2}) {
    final active = activeIndexAt(positionMs);
    if (active < 0) {
      return _segments.take(radius + 1).toList();
    }
    final start = (active - radius).clamp(0, _segments.length);
    final end = (active + radius + 1).clamp(0, _segments.length);
    return _segments.sublist(start, end);
  }

  /// The ordered segments, for rendering.
  List<LyricSegment> get segments => List.unmodifiable(_segments);

  /// Seeks result from tapping a timestamped line.
  Duration startOf(int index) =>
      Duration(milliseconds: _segments[index].startMs);
}
