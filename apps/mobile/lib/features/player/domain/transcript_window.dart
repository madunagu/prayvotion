import '../../../core/playback/lyrics_sync.dart';

class TranscriptSegment {
  final String id;
  final int sequence;
  final int startMs;
  final int endMs;
  final String text;
  final String segmentType;

  const TranscriptSegment({
    required this.id,
    required this.sequence,
    required this.startMs,
    required this.endMs,
    required this.text,
    required this.segmentType,
  });

  factory TranscriptSegment.fromJson(Map<String, dynamic> json) =>
      TranscriptSegment(
        id: json['id']?.toString() ?? '',
        sequence: (json['sequence'] as num?)?.toInt() ?? 0,
        startMs: (json['start_ms'] as num?)?.toInt() ?? 0,
        endMs: (json['end_ms'] as num?)?.toInt() ?? 0,
        text: (json['text'] ?? '').toString(),
        segmentType: (json['segment_type'] ?? 'unknown').toString(),
      );
}

class TranscriptWindow {
  final bool available;
  final bool machineGenerated;
  final String? language;
  final int? version;
  final List<TranscriptSegment> segments;

  const TranscriptWindow({
    required this.available,
    required this.machineGenerated,
    this.language,
    this.version,
    required this.segments,
  });

  factory TranscriptWindow.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const TranscriptWindow(
        available: false,
        machineGenerated: false,
        segments: [],
      );
    }
    return TranscriptWindow(
      available: json['available'] as bool? ?? false,
      machineGenerated: json['is_machine_generated'] as bool? ?? false,
      language: json['language']?.toString(),
      version: (json['version_number'] as num?)?.toInt(),
      segments: ((json['segments'] as List?) ?? [])
          .map(
            (e) =>
                TranscriptSegment.fromJson((e as Map).cast<String, dynamic>()),
          )
          .toList(),
    );
  }

  LyricsSync get lyrics => LyricsSync.from(
    segments
        .map(
          (s) => LyricSegment(
            startMs: s.startMs,
            endMs: s.endMs,
            text: s.text,
            source: s.segmentType,
          ),
        )
        .toList(),
  );
}
