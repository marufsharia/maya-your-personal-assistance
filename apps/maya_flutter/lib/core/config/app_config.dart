class AppConfig {
  const AppConfig._();

  static const aiApiBaseUrl = String.fromEnvironment(
    'MAYA_AI_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
}
