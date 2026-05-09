/// Keyboard layout models for smart keyboard feature
///
/// Supports multiple languages and customizable key arrangements

/// Represents a single key on the keyboard
class KeyboardKey {
  final String id;
  final String label;
  final String? secondaryLabel; // For shift or alternative display
  final String keyCode;
  final KeyType keyType;
  final String? description;

  KeyboardKey({
    required this.id,
    required this.label,
    this.secondaryLabel,
    required this.keyCode,
    required this.keyType,
    this.description,
  });

  factory KeyboardKey.fromJson(Map<String, dynamic> json) {
    return KeyboardKey(
      id: json['id'] as String,
      label: json['label'] as String,
      secondaryLabel: json['secondaryLabel'] as String?,
      keyCode: json['keyCode'] as String,
      keyType: KeyType.values.byName(json['keyType'] as String),
      description: json['description'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'secondaryLabel': secondaryLabel,
      'keyCode': keyCode,
      'keyType': keyType.name,
      'description': description,
    };
  }
}

/// Type of keyboard key
enum KeyType {
  character,
  modifier, // Shift, Ctrl, Alt
  action, // Backspace, Delete, Enter
  space,
  language,
  settings,
  microphone,
  special,
}

/// Represents a row of keys on the keyboard
class KeyboardRow {
  final List<KeyboardKey> keys;

  KeyboardRow({required this.keys});

  factory KeyboardRow.fromJson(Map<String, dynamic> json) {
    return KeyboardRow(
      keys: (json['keys'] as List)
          .map((k) => KeyboardKey.fromJson(k as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'keys': keys.map((k) => k.toJson()).toList(),
    };
  }
}

/// Complete keyboard layout definition
class KeyboardLayout {
  final String id;
  final String language;
  final String languageName;
  final List<KeyboardRow> rows;
  final String? description;
  final DateTime createdAt;
  final DateTime? updatedAt;

  KeyboardLayout({
    required this.id,
    required this.language,
    required this.languageName,
    required this.rows,
    this.description,
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory KeyboardLayout.fromJson(Map<String, dynamic> json) {
    return KeyboardLayout(
      id: json['id'] as String,
      language: json['language'] as String,
      languageName: json['languageName'] as String,
      rows: (json['rows'] as List)
          .map((r) => KeyboardRow.fromJson(r as Map<String, dynamic>))
          .toList(),
      description: json['description'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'language': language,
      'languageName': languageName,
      'rows': rows.map((r) => r.toJson()).toList(),
      'description': description,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  // Get total number of keys
  int get totalKeys => rows.fold(0, (sum, row) => sum + row.keys.length);
}

/// Enum for supported languages
enum SupportedLanguage {
  english('en', 'English'),
  bangla('bn', 'Bangla'),
  banglish('bn-phonetic', 'Banglish (Phonetic)'),
  hindi('hi', 'Hindi'),
  spanish('es', 'Spanish'),
  french('fr', 'French'),
  german('de', 'German'),
  chinese('zh', 'Chinese'),
  japanese('ja', 'Japanese'),
  arabic('ar', 'Arabic'),
  ;

  final String code;
  final String displayName;

  const SupportedLanguage(this.code, this.displayName);

  static SupportedLanguage? fromCode(String code) {
    try {
      return SupportedLanguage.values.firstWhere((l) => l.code == code);
    } catch (e) {
      return null;
    }
  }
}
