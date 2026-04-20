class AiHistoryEntry {
  const AiHistoryEntry({
    required this.id,
    required this.operation,
    required this.inputText,
    required this.outputText,
    required this.provider,
    required this.createdAt,
    required this.tone,
    required this.sourceLanguage,
    required this.targetLanguage,
  });

  final int id;
  final String operation;
  final String inputText;
  final String outputText;
  final String provider;
  final DateTime createdAt;
  final String tone;
  final String sourceLanguage;
  final String targetLanguage;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'operation': operation,
      'input_text': inputText,
      'output_text': outputText,
      'provider': provider,
      'created_at': createdAt.toIso8601String(),
      'tone': tone,
      'source_language': sourceLanguage,
      'target_language': targetLanguage,
    };
  }

  static AiHistoryEntry fromMap(Map<String, Object?> map) {
    return AiHistoryEntry(
      id: map['id'] as int,
      operation: map['operation'] as String,
      inputText: map['input_text'] as String,
      outputText: map['output_text'] as String,
      provider: map['provider'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      tone: map['tone'] as String,
      sourceLanguage: map['source_language'] as String,
      targetLanguage: map['target_language'] as String,
    );
  }
}
