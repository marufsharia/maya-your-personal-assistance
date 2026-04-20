class Plugin {
  final String id;
  final String name;
  final String entryPoint;
  final String? icon;
  final String? category;
  final bool enabled;

  const Plugin({
    required this.id,
    required this.name,
    required this.entryPoint,
    this.icon,
    this.category,
    this.enabled = true,
  });

  factory Plugin.fromJson(Map<String, dynamic> json) {
    return Plugin(
      id: json['id'] as String,
      name: json['name'] as String,
      entryPoint: json['entry'] as String,
      icon: json['icon'] as String?,
      category: json['category'] as String?,
      enabled: json['enabled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'entry': entryPoint,
      'icon': icon,
      'category': category,
      'enabled': enabled,
    };
  }
}
