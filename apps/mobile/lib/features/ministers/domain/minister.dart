/// Catalogue artist (`CatalogueResource` payload for `artists`).
class Minister {
  final String id;
  final String name;
  final List<String> aliases;

  const Minister({
    required this.id,
    required this.name,
    this.aliases = const [],
  });

  factory Minister.fromJson(Map<String, dynamic> json) => Minister(
    id: json['id']?.toString() ?? '',
    name: (json['name'] ?? json['title'] ?? 'Unnamed minister').toString(),
    aliases: ((json['aliases'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
  );
}
