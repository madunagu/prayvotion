/// Ordered, labelled person entry in a hierarchy (media credits, event
/// featured list, or church team). Mirrors the API `people` payload:
/// `{id, name, role, role_label, display_order}`.
class HierarchyPerson {
  final String id;
  final String name;
  final String? role;
  final String? roleLabel;
  final int displayOrder;

  const HierarchyPerson({
    required this.id,
    required this.name,
    this.role,
    this.roleLabel,
    this.displayOrder = 0,
  });

  /// Display label: prefer the human label, fall back to the machine role.
  String get label => (roleLabel?.trim().isNotEmpty ?? false)
      ? roleLabel!.trim()
      : (role?.trim() ?? '');

  factory HierarchyPerson.fromJson(Map<String, dynamic> json) =>
      HierarchyPerson(
        id: json['id']?.toString() ?? '',
        name: (json['name'] ?? 'Unnamed').toString(),
        role: json['role']?.toString(),
        roleLabel: json['role_label']?.toString(),
        displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
      );

  /// Parses a hierarchy list (objects) and sorts by display_order.
  /// Plain strings (legacy payloads) become unlabelled people.
  static List<HierarchyPerson> parseList(Object? value) {
    final people = <HierarchyPerson>[];
    if (value is List) {
      for (final raw in value) {
        if (raw is Map) {
          people.add(HierarchyPerson.fromJson(raw.cast<String, dynamic>()));
        } else if (raw != null) {
          people.add(HierarchyPerson(id: '', name: raw.toString()));
        }
      }
    }
    people.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return people;
  }

  static String namesOf(List<HierarchyPerson> people) =>
      people.map((p) => p.name).join(', ');
}

/// Canonical minister profile (`GET /catalogue/artists/{id}/profile`):
/// identity + everything linked to this person across the hierarchy.
class MinisterProfile {
  final String id;
  final String name;
  final String? description;
  final List<String> aliases;
  final int mediaCount;
  final int eventsFeaturedCount;
  final int churchTeamsCount;
  final List<Map<String, dynamic>> media;
  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> organisations;
  final bool following;

  const MinisterProfile({
    required this.id,
    required this.name,
    this.description,
    this.aliases = const [],
    this.mediaCount = 0,
    this.eventsFeaturedCount = 0,
    this.churchTeamsCount = 0,
    this.media = const [],
    this.events = const [],
    this.organisations = const [],
    this.following = false,
  });

  factory MinisterProfile.fromJson(Map<String, dynamic> json) {
    final counts = (json['counts'] as Map?) ?? const {};
    List<Map<String, dynamic>> maps(Object? value) => ((value as List?) ?? [])
        .whereType<Map>()
        .map((e) => e.cast<String, dynamic>())
        .toList();
    return MinisterProfile(
      id: json['id']?.toString() ?? '',
      name: (json['name'] ?? 'Unnamed minister').toString(),
      description: json['description']?.toString(),
      aliases: ((json['aliases'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      mediaCount: (counts['media'] as num?)?.toInt() ?? 0,
      eventsFeaturedCount: (counts['events_featured'] as num?)?.toInt() ?? 0,
      churchTeamsCount: (counts['church_teams'] as num?)?.toInt() ?? 0,
      media: maps(json['media']),
      events: maps(json['events']),
      organisations: maps(json['organisations']),
      following: json['following'] == true,
    );
  }
}

/// Track credit as shown on a minister profile / media detail.
class TrackCredit {
  final String mediaId;
  final String title;
  final String mediaType;
  final String? role;
  final String? roleLabel;
  final int displayOrder;
  final List<HierarchyPerson> people;

  const TrackCredit({
    required this.mediaId,
    required this.title,
    required this.mediaType,
    this.role,
    this.roleLabel,
    this.displayOrder = 0,
    this.people = const [],
  });

  factory TrackCredit.fromJson(Map<String, dynamic> json) => TrackCredit(
    mediaId: (json['id'] ?? json['media_id'] ?? '').toString(),
    title: (json['title'] ?? 'Untitled').toString(),
    mediaType: (json['media_type'] ?? 'audio').toString(),
    role: json['role']?.toString(),
    roleLabel: json['role_label']?.toString(),
    displayOrder: (json['display_order'] as num?)?.toInt() ?? 0,
    people: HierarchyPerson.parseList(json['artists']),
  );

  String get label => (roleLabel?.trim().isNotEmpty ?? false)
      ? roleLabel!.trim()
      : (role ?? '');
}
