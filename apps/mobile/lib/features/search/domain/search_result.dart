/// One search hit. Transcript hits carry start/end milliseconds for timestamp jumps.
class SearchResult {
  final String type; // 'media' | 'transcript_segment'
  final String id;
  final String title;
  final String? excerpt;
  final String matchType; // exact | typo | alias | prefix | semantic
  final Duration? start;
  final Duration? end;
  final int? transcriptVersion;
  final String? segmentId;
  final String? language;

  const SearchResult({
    required this.type,
    required this.id,
    required this.title,
    this.excerpt,
    required this.matchType,
    this.start,
    this.end,
    this.transcriptVersion,
    this.segmentId,
    this.language,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
    type: json['type']?.toString() ?? 'media',
    // Server hits carry the media id in `id` (see SearchController payload).
    id: (json['id'] ?? json['media_id'] ?? '').toString(),
    title: (json['title'] ?? 'Untitled').toString(),
    excerpt: json['excerpt'] as String?,
    matchType: json['match_type'] as String? ?? 'exact',
    start: json['start_ms'] == null
        ? null
        : Duration(milliseconds: (json['start_ms'] as num).toInt()),
    end: json['end_ms'] == null
        ? null
        : Duration(milliseconds: (json['end_ms'] as num).toInt()),
    transcriptVersion: (json['transcript_version'] as num?)?.toInt(),
    segmentId: json['segment_id'] as String?,
    language: json['language'] as String?,
  );

  bool get isTranscript => type == 'transcript_segment';
}
