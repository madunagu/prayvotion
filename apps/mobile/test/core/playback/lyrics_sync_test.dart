import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/playback/lyrics_sync.dart';

LyricSegment _seg(int start, int end, String text) =>
    LyricSegment(startMs: start, endMs: end, text: text, source: 'transcript');

void main() {
  final sync = LyricsSync.from([
    _seg(1000, 3000, 'line 1'),
    _seg(3000, 5000, 'line 2'),
    _seg(5000, 8000, 'line 3'),
  ]);

  test('binary search finds the active segment at boundaries', () {
    expect(sync.activeIndexAt(0), -1);
    expect(sync.activeIndexAt(1000), 0);
    expect(sync.activeIndexAt(2999), 0);
    expect(
      sync.activeIndexAt(3000),
      1,
      reason: 'boundary belongs to the next line',
    );
    expect(sync.activeIndexAt(7000), 2);
  });

  test('window shows previous, current and upcoming lines', () {
    final window = sync.windowAt(3500, radius: 1);
    expect(window.map((s) => s.text), ['line 1', 'line 2', 'line 3']);
  });

  test('tapping a line seeks to its start timestamp', () {
    expect(sync.startOf(2), const Duration(milliseconds: 5000));
  });

  test('unsorted input is ordered by start time', () {
    final reordered = LyricsSync.from([
      _seg(5000, 8000, 'third'),
      _seg(1000, 3000, 'first'),
    ]);
    expect(reordered.activeIndexAt(2000), 0);
  });
}
