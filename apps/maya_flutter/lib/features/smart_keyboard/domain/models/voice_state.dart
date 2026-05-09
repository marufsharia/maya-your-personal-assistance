/// Voice state models for smart keyboard feature

/// Enum for voice recording states
enum VoiceRecordingState {
  idle,
  recording,
  processing,
  error,
}

/// Enum for voice command types
enum VoiceCommandType {
  dictation, // Regular speech-to-text
  command, // Special commands like "delete last word"
  punctuation, // "period", "comma", etc.
  emoji, // Emoji insertion
  mixed, // Mixed command + dictation
}

/// Represents a recognized voice input
class VoiceInput {
  final String id;
  final String text;
  final String recognizedLanguage;
  final double confidence;
  final VoiceCommandType commandType;
  final List<String> alternativeTexts;
  final Duration recordingDuration;
  final DateTime timestamp;
  final String? rawAudioPath; // Local path to audio file (for caching)

  VoiceInput({
    required this.id,
    required this.text,
    required this.recognizedLanguage,
    required this.confidence,
    required this.commandType,
    required this.recordingDuration,
    this.alternativeTexts = const [],
    DateTime? timestamp,
    this.rawAudioPath,
  }) : timestamp = timestamp ?? DateTime.now();

  factory VoiceInput.fromJson(Map<String, dynamic> json) {
    return VoiceInput(
      id: json['id'] as String,
      text: json['text'] as String,
      recognizedLanguage: json['recognizedLanguage'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      commandType:
          VoiceCommandType.values.byName(json['commandType'] as String),
      recordingDuration: Duration(
        milliseconds: json['recordingDurationMs'] as int,
      ),
      alternativeTexts:
          List<String>.from(json['alternativeTexts'] as List? ?? []),
      timestamp: DateTime.parse(json['timestamp'] as String),
      rawAudioPath: json['rawAudioPath'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'recognizedLanguage': recognizedLanguage,
      'confidence': confidence,
      'commandType': commandType.name,
      'recordingDurationMs': recordingDuration.inMilliseconds,
      'alternativeTexts': alternativeTexts,
      'timestamp': timestamp.toIso8601String(),
      'rawAudioPath': rawAudioPath,
    };
  }

  // Check if this is a special command
  bool get isCommand =>
      commandType != VoiceCommandType.dictation &&
      commandType != VoiceCommandType.mixed;
}

/// Represents voice recognition error
class VoiceRecognitionError {
  final String code;
  final String message;
  final String? details;
  final DateTime timestamp;

  VoiceRecognitionError({
    required this.code,
    required this.message,
    this.details,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  factory VoiceRecognitionError.fromJson(Map<String, dynamic> json) {
    return VoiceRecognitionError(
      code: json['code'] as String,
      message: json['message'] as String,
      details: json['details'] as String?,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'message': message,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

/// Voice processing configuration
class VoiceConfig {
  final Duration recordingTimeout;
  final Duration silenceTimeout;
  final double minConfidenceScore;
  final bool autoStartRecording;
  final bool enableLanguageDetection;
  final bool enableCommandDetection;
  final String defaultLanguage;
  final List<String> supportedLanguages;

  const VoiceConfig({
    this.recordingTimeout = const Duration(seconds: 30),
    this.silenceTimeout = const Duration(seconds: 3),
    this.minConfidenceScore = 0.7,
    this.autoStartRecording = false,
    this.enableLanguageDetection = true,
    this.enableCommandDetection = true,
    this.defaultLanguage = 'en',
    this.supportedLanguages = const ['en', 'bn', 'hi', 'es', 'fr'],
  });

  factory VoiceConfig.fromJson(Map<String, dynamic> json) {
    return VoiceConfig(
      recordingTimeout: Duration(
        seconds: json['recordingTimeoutSeconds'] as int? ?? 30,
      ),
      silenceTimeout: Duration(
        seconds: json['silenceTimeoutSeconds'] as int? ?? 3,
      ),
      minConfidenceScore:
          (json['minConfidenceScore'] as num?)?.toDouble() ?? 0.7,
      autoStartRecording: json['autoStartRecording'] as bool? ?? false,
      enableLanguageDetection: json['enableLanguageDetection'] as bool? ?? true,
      enableCommandDetection: json['enableCommandDetection'] as bool? ?? true,
      defaultLanguage: json['defaultLanguage'] as String? ?? 'en',
      supportedLanguages: List<String>.from(
          json['supportedLanguages'] as List? ?? const ['en']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'recordingTimeoutSeconds': recordingTimeout.inSeconds,
      'silenceTimeoutSeconds': silenceTimeout.inSeconds,
      'minConfidenceScore': minConfidenceScore,
      'autoStartRecording': autoStartRecording,
      'enableLanguageDetection': enableLanguageDetection,
      'enableCommandDetection': enableCommandDetection,
      'defaultLanguage': defaultLanguage,
      'supportedLanguages': supportedLanguages,
    };
  }
}
