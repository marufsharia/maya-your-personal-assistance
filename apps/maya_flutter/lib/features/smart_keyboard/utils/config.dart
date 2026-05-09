/// Environment configuration for smart keyboard voice service

class VoiceServiceConfig {
  /// Voice service base URL
  static const String baseUrl = String.fromEnvironment(
    'VOICE_SERVICE_URL',
    defaultValue: 'http://localhost:8000',
  );

  /// Voice service port
  static const int servicePort = int.fromEnvironment(
    'VOICE_SERVICE_PORT',
    defaultValue: 8000,
  );

  /// Service timeout in seconds
  static const int serviceTimeout = int.fromEnvironment(
    'SERVICE_TIMEOUT',
    defaultValue: 30,
  );

  /// Enable voice input on startup
  static const bool enableVoiceOnStartup = bool.fromEnvironment(
    'ENABLE_VOICE_STARTUP',
    defaultValue: false,
  );

  /// Global hotkey combination
  static const String globalHotkey = String.fromEnvironment(
    'GLOBAL_HOTKEY',
    defaultValue: 'ctrl+alt+v',
  );

  /// Database path for settings
  static const String settingsDbPath = String.fromEnvironment(
    'SETTINGS_DB_PATH',
    defaultValue: 'local_storage/smart_keyboard_settings.db',
  );
}
