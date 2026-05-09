import '../../../core/config/app_config.dart';

class AiRuntimeSettings {
  const AiRuntimeSettings({
    required this.baseUrl,
    required this.provider,
    required this.model,
    required this.geminiApiKey,
  });

  final String baseUrl;
  final String provider;
  final String model;
  final String geminiApiKey;

  factory AiRuntimeSettings.defaults() {
    return const AiRuntimeSettings(
      baseUrl: AppConfig.aiApiBaseUrl,
      provider: 'gemini',
      model: 'gemini-1.5-flash',
      geminiApiKey: '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'base_url': baseUrl,
      'provider': provider,
      'model': model,
      'gemini_api_key': geminiApiKey,
    };
  }

  factory AiRuntimeSettings.fromMap(Map<String, dynamic> map) {
    return AiRuntimeSettings(
      baseUrl: (map['base_url'] as String?)?.trim().isNotEmpty == true
          ? (map['base_url'] as String).trim()
          : AppConfig.aiApiBaseUrl,
      provider: (map['provider'] as String?)?.trim().isNotEmpty == true
          ? (map['provider'] as String).trim()
          : 'gemini',
      model: (map['model'] as String?)?.trim().isNotEmpty == true
          ? (map['model'] as String).trim()
          : 'gemini-1.5-flash',
      geminiApiKey: (map['gemini_api_key'] as String?) ?? '',
    );
  }
}
