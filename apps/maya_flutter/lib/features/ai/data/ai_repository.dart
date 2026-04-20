import '../domain/ai_history_entry.dart';
import '../domain/ai_provider.dart';
import 'ai_api_client.dart';
import 'ai_history_store.dart';

class AiRepository implements AiProvider {
  AiRepository({AiApiClient? apiClient, AiHistoryStore? historyStore})
      : _apiClient = apiClient ?? AiApiClient(),
        _historyStore = historyStore ?? AiHistoryStore();

  final AiApiClient _apiClient;
  final AiHistoryStore _historyStore;

  @override
  Future<bool> checkHealth() => _apiClient.checkHealth();

  @override
  Future<String> rewrite({required String text, required String tone}) {
    return _apiClient.rewrite(text: text, tone: tone);
  }

  @override
  Future<String> summarize({required String text}) {
    return _apiClient.summarize(text: text);
  }

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return _apiClient.translate(
      text: text,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }

  @override
  Stream<String> streamRewrite({required String text, required String tone}) {
    return _apiClient.streamRewrite(text: text, tone: tone);
  }

  @override
  Stream<String> streamSummarize({required String text}) {
    return _apiClient.streamSummarize(text: text);
  }

  @override
  Stream<String> streamTranslate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return _apiClient.streamTranslate(
      text: text,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }

  Future<List<AiHistoryEntry>> listHistory() {
    return _historyStore.listRecent();
  }

  Future<void> clearHistory() => _historyStore.clear();

  Future<AiHistoryEntry> recordHistory({
    required String operation,
    required String inputText,
    required String outputText,
    required String tone,
    required String sourceLanguage,
    required String targetLanguage,
  }) {
    return _historyStore.save(
      operation: operation,
      inputText: inputText,
      outputText: outputText,
      provider: 'fastapi',
      tone: tone,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }
}
