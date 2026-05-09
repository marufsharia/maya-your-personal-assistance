class AppConfig {
  const AppConfig._();

  static const aiApiBaseUrl = String.fromEnvironment(
    'MAYA_AI_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const syncApiBaseUrl = String.fromEnvironment(
    'MAYA_SYNC_BASE_URL',
    defaultValue: 'http://127.0.0.1:8001',
  );

  static const useWebSocketSync = bool.fromEnvironment(
    'MAYA_USE_WS_SYNC',
    defaultValue: false,
  );
}
