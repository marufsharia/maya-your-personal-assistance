import 'package:path/path.dart' as p;

class ClipboardEntry {
  const ClipboardEntry({
    required this.id,
    required this.content,
    required this.type,
    required this.source,
    required this.isPinned,
    required this.isFavorite,
    required this.category,
    required this.tags,
    required this.isSensitive,
    required this.copyCount,
    required this.lastCopiedAt,
    required this.createdAt,
    this.imagePath,
  });

  final int id;
  final String content;
  final String type;
  final String source;
  final String? imagePath;
  final bool isPinned;
  final bool isFavorite;
  final String category;
  final List<String> tags;
  final bool isSensitive;
  final int copyCount;
  final DateTime? lastCopiedAt;
  final DateTime createdAt;

  int get charCount => content.runes.length;

  String get shortPreview {
    if (imagePath != null) {
      return '[Image] ${p.basename(imagePath!)}';
    }

    final normalized = content.replaceAll('\n', ' ').trim();
    if (normalized.length <= 140) {
      return normalized;
    }
    return '${normalized.substring(0, 137)}...';
  }

  ClipboardEntry copyWith({
    int? id,
    String? content,
    String? type,
    String? source,
    bool? isPinned,
    bool? isFavorite,
    String? category,
    List<String>? tags,
    bool? isSensitive,
    int? copyCount,
    DateTime? lastCopiedAt,
    DateTime? createdAt,
    String? imagePath,
  }) {
    return ClipboardEntry(
      id: id ?? this.id,
      content: content ?? this.content,
      type: type ?? this.type,
      source: source ?? this.source,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      isSensitive: isSensitive ?? this.isSensitive,
      copyCount: copyCount ?? this.copyCount,
      lastCopiedAt: lastCopiedAt ?? this.lastCopiedAt,
      createdAt: createdAt ?? this.createdAt,
      imagePath: imagePath ?? this.imagePath,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'content': content,
      'type': type,
      'source': source,
      'is_pinned': isPinned ? 1 : 0,
      'is_favorite': isFavorite ? 1 : 0,
      'category': category,
      'tags_csv': tags.join(','),
      'is_sensitive': isSensitive ? 1 : 0,
      'copy_count': copyCount,
      'last_copied_at': lastCopiedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'image_path': imagePath,
    };
  }

  static ClipboardEntry fromMap(Map<String, Object?> map) {
    return ClipboardEntry(
      id: map['id'] as int,
      content: map['content'] as String,
      type: map['type'] as String,
      source: (map['source'] as String?) ?? 'unknown',
      isPinned: (map['is_pinned'] as int) == 1,
      isFavorite: (map['is_favorite'] as int?) == 1,
      category: (map['category'] as String?) ?? 'General',
      tags: ((map['tags_csv'] as String?) ?? '')
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toList(growable: false),
      isSensitive: (map['is_sensitive'] as int?) == 1,
      copyCount: (map['copy_count'] as int?) ?? 0,
      lastCopiedAt: (map['last_copied_at'] as String?) == null
          ? null
          : DateTime.parse(map['last_copied_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      imagePath: map['image_path'] as String?,
    );
  }
}
