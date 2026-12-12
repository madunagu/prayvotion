class TimelineItem {
  final String type; // media | event | post | devotional
  final String id;
  final String title;
  final String? excerpt;
  final String? imageUrl;
  final DateTime? publishedAt;
  final double score;
  final List<String> reasons;
  final Map<String, dynamic> payload;

  const TimelineItem({
    required this.type,
    required this.id,
    required this.title,
    this.excerpt,
    this.imageUrl,
    this.publishedAt,
    required this.score,
    required this.reasons,
    required this.payload,
  });

  factory TimelineItem.fromJson(Map<String, dynamic> json) => TimelineItem(
    type: json['type'] as String? ?? 'media',
    id: (json['id'] ?? json['media_id'] ?? '').toString(),
    title: (json['title'] ?? 'Untitled').toString(),
    excerpt: json['excerpt']?.toString(),
    imageUrl: json['image_url']?.toString(),
    publishedAt: json['published_at'] == null
        ? null
        : DateTime.tryParse(json['published_at'] as String),
    score: (json['score'] as num?)?.toDouble() ?? 0,
    reasons: ((json['reasons'] as List?) ?? [])
        .map((e) => e.toString())
        .toList(),
    payload: (json['data'] as Map?)?.cast<String, dynamic>() ?? const {},
  );

  String get route {
    switch (type) {
      case 'post':
        return '/posts/$id';
      case 'devotional':
        return '/devotionals/$id';
      case 'media':
        return '/media/$id';
      case 'event':
        return '/events/$id';
      default:
        return '/media/$id';
    }
  }
}

class PostImage {
  final String id;
  final String url;
  final String? caption;
  final String? altText;
  final int sequence;

  const PostImage({
    required this.id,
    required this.url,
    this.caption,
    this.altText,
    required this.sequence,
  });

  factory PostImage.fromJson(Map<String, dynamic> json) => PostImage(
    id: json['id']?.toString() ?? '',
    url: json['url']?.toString() ?? '',
    caption: json['caption']?.toString(),
    altText: json['alt_text']?.toString(),
    sequence: (json['sequence'] as num?)?.toInt() ?? 0,
  );
}

class PostDetail {
  final String id;
  final String title;
  final String body;
  final String? excerpt;
  final DateTime? publishedAt;
  final List<PostImage> images;
  final int likeCount;
  final int viewCount;
  final bool likedByMe;

  const PostDetail({
    required this.id,
    required this.title,
    required this.body,
    this.excerpt,
    this.publishedAt,
    required this.images,
    this.likeCount = 0,
    this.viewCount = 0,
    this.likedByMe = false,
  });

  factory PostDetail.fromJson(Map<String, dynamic> json) => PostDetail(
    id: json['id']?.toString() ?? '',
    title: (json['title'] ?? 'Untitled').toString(),
    body: (json['body'] ?? '').toString(),
    excerpt: json['excerpt']?.toString(),
    publishedAt: json['published_at'] == null
        ? null
        : DateTime.tryParse(json['published_at'] as String),
    images: ((json['images'] as List?) ?? [])
        .map((e) => PostImage.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
    viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
    likedByMe: json['liked_by_me'] == true,
  );
}

class ScriptureRef {
  final String label;
  final String? text;
  final String translation;
  final String? context;

  const ScriptureRef({
    required this.label,
    this.text,
    required this.translation,
    this.context,
  });

  factory ScriptureRef.fromJson(Map<String, dynamic> json) => ScriptureRef(
    label: (json['label'] ?? '').toString(),
    text: json['text']?.toString(),
    translation: (json['translation'] ?? 'KJV').toString(),
    context: json['context']?.toString(),
  );
}

class PrayerPoint {
  final String id;
  final int sequence;
  final String? title;
  final String body;
  final List<ScriptureRef> scriptures;

  const PrayerPoint({
    required this.id,
    required this.sequence,
    this.title,
    required this.body,
    required this.scriptures,
  });

  factory PrayerPoint.fromJson(Map<String, dynamic> json) => PrayerPoint(
    id: json['id']?.toString() ?? '',
    sequence: (json['sequence'] as num?)?.toInt() ?? 0,
    title: json['title']?.toString(),
    body: (json['body'] ?? '').toString(),
    scriptures: ((json['scriptures'] as List?) ?? [])
        .map((e) => ScriptureRef.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
  );
}

class DevotionalDetail {
  final String id;
  final String title;
  final String? summary;
  final String? body;
  final String? imageUrl;
  final List<ScriptureRef> themeScriptures;
  final List<PrayerPoint> prayerPoints;
  final int likeCount;
  final int viewCount;
  final bool likedByMe;

  const DevotionalDetail({
    required this.id,
    required this.title,
    this.summary,
    this.body,
    this.imageUrl,
    required this.themeScriptures,
    required this.prayerPoints,
    this.likeCount = 0,
    this.viewCount = 0,
    this.likedByMe = false,
  });

  factory DevotionalDetail.fromJson(
    Map<String, dynamic> json,
  ) => DevotionalDetail(
    id: json['id']?.toString() ?? '',
    title: (json['title'] ?? 'Untitled').toString(),
    summary: json['summary']?.toString(),
    body: json['body']?.toString(),
    imageUrl: json['image_url']?.toString(),
    themeScriptures: ((json['theme_scriptures'] as List?) ?? [])
        .map((e) => ScriptureRef.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    prayerPoints: ((json['prayer_points'] as List?) ?? [])
        .map((e) => PrayerPoint.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
    viewCount: (json['view_count'] as num?)?.toInt() ?? 0,
    likedByMe: json['liked_by_me'] == true,
  );
}
