/// Keyboard settings and preferences models

/// Keyboard theme configuration
class KeyboardTheme {
  final String id;
  final String name;
  final int primaryColor;
  final int secondaryColor;
  final int backgroundColor;
  final int textColor;
  final double cornerRadius;
  final double keyHeight;
  final double fontSize;
  final String fontFamily;
  final double opacity;

  const KeyboardTheme({
    required this.id,
    required this.name,
    this.primaryColor = 0xFF6200EE,
    this.secondaryColor = 0xFF03DAC6,
    this.backgroundColor = 0xFF121212,
    this.textColor = 0xFFFFFFFF,
    this.cornerRadius = 8.0,
    this.keyHeight = 48.0,
    this.fontSize = 18.0,
    this.fontFamily = 'Roboto',
    this.opacity = 0.95,
  });

  factory KeyboardTheme.fromJson(Map<String, dynamic> json) {
    return KeyboardTheme(
      id: json['id'] as String,
      name: json['name'] as String,
      primaryColor: json['primaryColor'] as int? ?? 0xFF6200EE,
      secondaryColor: json['secondaryColor'] as int? ?? 0xFF03DAC6,
      backgroundColor: json['backgroundColor'] as int? ?? 0xFF121212,
      textColor: json['textColor'] as int? ?? 0xFFFFFFFF,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 8.0,
      keyHeight: (json['keyHeight'] as num?)?.toDouble() ?? 48.0,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18.0,
      fontFamily: json['fontFamily'] as String? ?? 'Roboto',
      opacity: (json['opacity'] as num?)?.toDouble() ?? 0.95,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'primaryColor': primaryColor,
      'secondaryColor': secondaryColor,
      'backgroundColor': backgroundColor,
      'textColor': textColor,
      'cornerRadius': cornerRadius,
      'keyHeight': keyHeight,
      'fontSize': fontSize,
      'fontFamily': fontFamily,
      'opacity': opacity,
    };
  }

  // Predefined themes
  static const dark = KeyboardTheme(
    id: 'theme_dark',
    name: 'Dark',
    primaryColor: 0xFF6200EE,
    secondaryColor: 0xFF03DAC6,
    backgroundColor: 0xFF121212,
    textColor: 0xFFFFFFFF,
  );

  static const light = KeyboardTheme(
    id: 'theme_light',
    name: 'Light',
    primaryColor: 0xFF6200EE,
    secondaryColor: 0xFF03DAC6,
    backgroundColor: 0xFFFFFFFF,
    textColor: 0xFF000000,
  );

  static const highContrast = KeyboardTheme(
    id: 'theme_high_contrast',
    name: 'High Contrast',
    primaryColor: 0xFFFFD700,
    secondaryColor: 0xFF00FF00,
    backgroundColor: 0xFF000000,
    textColor: 0xFFFFFF00,
  );

  static const ocean = KeyboardTheme(
    id: 'theme_ocean',
    name: 'Ocean',
    primaryColor: 0xFF006D77,
    secondaryColor: 0xFF83C5BE,
    backgroundColor: 0xFF0B1F24,
    textColor: 0xFFEAF4F4,
  );

  static const sunset = KeyboardTheme(
    id: 'theme_sunset',
    name: 'Sunset',
    primaryColor: 0xFFE76F51,
    secondaryColor: 0xFFF4A261,
    backgroundColor: 0xFF1F130F,
    textColor: 0xFFFFF3E6,
  );

  static const graphite = KeyboardTheme(
    id: 'theme_graphite',
    name: 'Graphite',
    primaryColor: 0xFF9E9E9E,
    secondaryColor: 0xFF6C757D,
    backgroundColor: 0xFF111111,
    textColor: 0xFFF5F5F5,
  );

  static const List<KeyboardTheme> themePresets = [
    dark,
    light,
    highContrast,
    ocean,
    sunset,
    graphite,
  ];
}

/// Keyboard layout preferences
class KeyboardLayoutPreference {
  final String layoutId;
  final bool showSecondaryLabels;
  final bool showKeyDescriptions;
  final bool enableAutoCorrect;
  final bool enableWordSuggestions;
  final int maxSuggestions;
  final bool enableEmojisearch;

  const KeyboardLayoutPreference({
    required this.layoutId,
    this.showSecondaryLabels = true,
    this.showKeyDescriptions = false,
    this.enableAutoCorrect = true,
    this.enableWordSuggestions = true,
    this.maxSuggestions = 3,
    this.enableEmojisearch = true,
  });

  factory KeyboardLayoutPreference.fromJson(Map<String, dynamic> json) {
    return KeyboardLayoutPreference(
      layoutId: json['layoutId'] as String,
      showSecondaryLabels: json['showSecondaryLabels'] as bool? ?? true,
      showKeyDescriptions: json['showKeyDescriptions'] as bool? ?? false,
      enableAutoCorrect: json['enableAutoCorrect'] as bool? ?? true,
      enableWordSuggestions: json['enableWordSuggestions'] as bool? ?? true,
      maxSuggestions: json['maxSuggestions'] as int? ?? 3,
      enableEmojisearch: json['enableEmojisearch'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'layoutId': layoutId,
      'showSecondaryLabels': showSecondaryLabels,
      'showKeyDescriptions': showKeyDescriptions,
      'enableAutoCorrect': enableAutoCorrect,
      'enableWordSuggestions': enableWordSuggestions,
      'maxSuggestions': maxSuggestions,
      'enableEmojisearch': enableEmojisearch,
    };
  }
}

/// Complete keyboard settings
class KeyboardSettings {
  final String id;
  final String userId;
  final KeyboardTheme theme;
  final KeyboardLayoutPreference layoutPreference;
  final bool autoStartOnBoot;
  final bool minimizeToTray;
  final String globalHotkey; // e.g., "ctrl+alt+v"
  final bool alwaysOnTop;
  final double windowWidth;
  final double windowHeight;
  final double positionX;
  final double positionY;
  final bool enableVoiceInput;
  final bool enableVoiceCommands;
  final DateTime createdAt;
  final DateTime? updatedAt;

  KeyboardSettings({
    required this.id,
    required this.userId,
    required this.theme,
    required this.layoutPreference,
    this.autoStartOnBoot = true,
    this.minimizeToTray = true,
    this.globalHotkey = 'ctrl+alt+v',
    this.alwaysOnTop = true,
    this.windowWidth = 800,
    this.windowHeight = 300,
    this.positionX = 0,
    this.positionY = 0,
    this.enableVoiceInput = true,
    this.enableVoiceCommands = true,
    DateTime? createdAt,
    this.updatedAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory KeyboardSettings.fromJson(Map<String, dynamic> json) {
    return KeyboardSettings(
      id: json['id'] as String,
      userId: json['userId'] as String,
      theme: KeyboardTheme.fromJson(json['theme'] as Map<String, dynamic>),
      layoutPreference: KeyboardLayoutPreference.fromJson(
        json['layoutPreference'] as Map<String, dynamic>,
      ),
      autoStartOnBoot: json['autoStartOnBoot'] as bool? ?? true,
      minimizeToTray: json['minimizeToTray'] as bool? ?? true,
      globalHotkey: json['globalHotkey'] as String? ?? 'ctrl+alt+v',
      alwaysOnTop: json['alwaysOnTop'] as bool? ?? true,
      windowWidth: (json['windowWidth'] as num?)?.toDouble() ?? 800,
      windowHeight: (json['windowHeight'] as num?)?.toDouble() ?? 300,
      positionX: (json['positionX'] as num?)?.toDouble() ?? 0,
      positionY: (json['positionY'] as num?)?.toDouble() ?? 0,
      enableVoiceInput: json['enableVoiceInput'] as bool? ?? true,
      enableVoiceCommands: json['enableVoiceCommands'] as bool? ?? true,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'theme': theme.toJson(),
      'layoutPreference': layoutPreference.toJson(),
      'autoStartOnBoot': autoStartOnBoot,
      'minimizeToTray': minimizeToTray,
      'globalHotkey': globalHotkey,
      'alwaysOnTop': alwaysOnTop,
      'windowWidth': windowWidth,
      'windowHeight': windowHeight,
      'positionX': positionX,
      'positionY': positionY,
      'enableVoiceInput': enableVoiceInput,
      'enableVoiceCommands': enableVoiceCommands,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  // Create default settings
  static KeyboardSettings createDefault(String userId) {
    return KeyboardSettings(
      id: 'settings_default_$userId',
      userId: userId,
      theme: KeyboardTheme.dark,
      layoutPreference: const KeyboardLayoutPreference(
        layoutId: 'layout_english',
      ),
    );
  }

  // Copy with modifications
  KeyboardSettings copyWith({
    String? id,
    String? userId,
    KeyboardTheme? theme,
    KeyboardLayoutPreference? layoutPreference,
    bool? autoStartOnBoot,
    bool? minimizeToTray,
    String? globalHotkey,
    bool? alwaysOnTop,
    double? windowWidth,
    double? windowHeight,
    double? positionX,
    double? positionY,
    bool? enableVoiceInput,
    bool? enableVoiceCommands,
  }) {
    return KeyboardSettings(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      theme: theme ?? this.theme,
      layoutPreference: layoutPreference ?? this.layoutPreference,
      autoStartOnBoot: autoStartOnBoot ?? this.autoStartOnBoot,
      minimizeToTray: minimizeToTray ?? this.minimizeToTray,
      globalHotkey: globalHotkey ?? this.globalHotkey,
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
      windowWidth: windowWidth ?? this.windowWidth,
      windowHeight: windowHeight ?? this.windowHeight,
      positionX: positionX ?? this.positionX,
      positionY: positionY ?? this.positionY,
      enableVoiceInput: enableVoiceInput ?? this.enableVoiceInput,
      enableVoiceCommands: enableVoiceCommands ?? this.enableVoiceCommands,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}
