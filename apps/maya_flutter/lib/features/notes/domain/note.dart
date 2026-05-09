class Note {
  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.isFavorite = false,
    this.category = 'General',
    this.tags = const [],
    this.color = 0xFFFFFFFF,
    this.isArchived = false,
    this.reminderAt,
    this.deletedAt,
  });

  final int id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;
  final bool isFavorite;
  final String category;
  final List<String> tags;
  final int color;
  final bool isArchived;
  final DateTime? reminderAt;
  final DateTime? deletedAt;

  int get charCount => content.runes.length;
  int get wordCount =>
      content.trim().isEmpty ? 0 : content.trim().split(RegExp(r'\s+')).length;

  String get plainText {
    return content
        .replaceAll(RegExp(r'#+ '), '')
        .replaceAll(RegExp(r'\*\*|__'), '')
        .replaceAll(RegExp(r'\*|_'), '')
        .replaceAll(RegExp(r'~~'), '')
        .replaceAll(RegExp(r'`'), '')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
        .trim();
  }

  String get shortPreview {
    final text = plainText;
    if (text.length <= 100) return text;
    return '${text.substring(0, 97)}...';
  }

  Note copyWith({
    int? id,
    String? title,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isPinned,
    bool? isFavorite,
    String? category,
    List<String>? tags,
    int? color,
    bool? isArchived,
    DateTime? reminderAt,
    DateTime? deletedAt,
  }) {
    return Note(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isPinned: isPinned ?? this.isPinned,
      isFavorite: isFavorite ?? this.isFavorite,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      color: color ?? this.color,
      isArchived: isArchived ?? this.isArchived,
      reminderAt: reminderAt ?? this.reminderAt,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_pinned': isPinned ? 1 : 0,
      'is_favorite': isFavorite ? 1 : 0,
      'category': category,
      'tags_csv': tags.join(','),
      'color': color,
      'is_archived': isArchived ? 1 : 0,
      'reminder_at': reminderAt?.toIso8601String(),
      'deleted_at': deletedAt?.toIso8601String(),
    };
  }

  static Note fromMap(Map<String, dynamic> map) {
    return Note(
      id: map['id'] as int,
      title: map['title'] as String,
      content: map['content'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      isPinned: (map['is_pinned'] as int) == 1,
      isFavorite: (map['is_favorite'] as int?) == 1,
      category: (map['category'] as String?) ?? 'General',
      tags: ((map['tags_csv'] as String?) ?? '')
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(),
      color: (map['color'] as int?) ?? 0xFFFFFFFF,
      isArchived: (map['is_archived'] as int?) == 1,
      reminderAt: map['reminder_at'] != null
          ? DateTime.parse(map['reminder_at'] as String)
          : null,
      deletedAt: map['deleted_at'] != null
          ? DateTime.parse(map['deleted_at'] as String)
          : null,
    );
  }
}

class NoteStats {
  const NoteStats({
    required this.total,
    required this.pinned,
    required this.favorites,
    required this.archived,
    required this.trashed,
    required this.recent,
  });

  final int total;
  final int pinned;
  final int favorites;
  final int archived;
  final int trashed;
  final int recent;
}
