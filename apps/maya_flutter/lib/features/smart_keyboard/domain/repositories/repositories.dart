/// Repositories (abstract interfaces) for smart keyboard
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

/// Abstract repository for keyboard layouts
abstract class KeyboardLayoutRepository {
  /// Get layout by language code
  Future<KeyboardLayout?> getLayout(String languageCode);

  /// Get all available layouts
  Future<List<KeyboardLayout>> getAllLayouts();

  /// Save custom layout
  Future<void> saveCustomLayout(KeyboardLayout layout);

  /// Delete custom layout
  Future<void> deleteCustomLayout(String layoutId);
}

/// Abstract repository for keyboard settings
abstract class KeyboardSettingsRepository {
  /// Get settings for user
  Future<KeyboardSettings?> getSettings(String userId);

  /// Save settings
  Future<void> saveSettings(KeyboardSettings settings);

  /// Update specific setting
  Future<void> updateSetting(String userId, String key, dynamic value);

  /// Reset to defaults
  Future<void> resetToDefaults(String userId);
}

/// Abstract repository for voice input history
abstract class VoiceHistoryRepository {
  /// Get voice input history
  Future<List<VoiceInput>> getHistory({
    int limit = 50,
    String? languageFilter,
  });

  /// Save voice input to history
  Future<void> saveVoiceInput(VoiceInput input);

  /// Delete voice input from history
  Future<void> deleteVoiceInput(String inputId);

  /// Clear all history
  Future<void> clearHistory();

  /// Get statistics
  Future<VoiceInputStats> getStatistics();
}

/// Voice input statistics
class VoiceInputStats {
  final int totalInputs;
  final int totalDuration; // in milliseconds
  final Map<String, int> languageDistribution;
  final double averageConfidence;
  final int errorCount;

  VoiceInputStats({
    required this.totalInputs,
    required this.totalDuration,
    required this.languageDistribution,
    required this.averageConfidence,
    required this.errorCount,
  });
}
