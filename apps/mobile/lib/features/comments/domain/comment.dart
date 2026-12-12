class Comment {
  final String id;
  final String? parentId;
  final String body;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? authorName;
  final String? authorId;
  final int replyCount;
  final Map<String, int> reactionCounts;
  final String? myReaction;
  final List<Comment> replies;

  const Comment({
    required this.id,
    this.parentId,
    required this.body,
    this.createdAt,
    this.updatedAt,
    this.authorName,
    this.authorId,
    this.replyCount = 0,
    this.reactionCounts = const {},
    this.myReaction,
    this.replies = const [],
  });

  /// Parses `{counts: {...}, my_reaction: ...}` (list payloads and the
  /// reaction toggle summary share this shape).
  static Map<String, int> reactionCountsOf(dynamic reactions) {
    final counts = reactions is Map ? reactions['counts'] : null;
    if (counts is! Map) return const {};
    return counts.map(
      (key, value) => MapEntry(key.toString(), (value as num?)?.toInt() ?? 0),
    );
  }

  static String? myReactionOf(dynamic reactions) =>
      reactions is Map ? reactions['my_reaction']?.toString() : null;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: json['id']?.toString() ?? '',
    parentId: json['parent_id']?.toString(),
    body: (json['body'] ?? '').toString(),
    createdAt: json['created_at'] == null
        ? null
        : DateTime.tryParse(json['created_at'] as String),
    updatedAt: json['updated_at'] == null
        ? null
        : DateTime.tryParse(json['updated_at'] as String),
    authorName: (json['author'] as Map?)?['name']?.toString(),
    authorId: (json['author'] as Map?)?['id']?.toString(),
    replyCount: (json['reply_count'] as num?)?.toInt() ?? 0,
    reactionCounts: reactionCountsOf(json['reactions']),
    myReaction: myReactionOf(json['reactions']),
    replies: ((json['replies'] as List?) ?? [])
        .map((e) => Comment.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
  );
}
