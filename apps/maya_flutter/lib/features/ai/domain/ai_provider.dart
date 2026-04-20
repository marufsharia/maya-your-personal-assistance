abstract class AiProvider {
  Future<bool> checkHealth();

  Future<String> rewrite({required String text, required String tone});

  Future<String> summarize({required String text});

  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });

  Stream<String> streamRewrite({required String text, required String tone});

  Stream<String> streamSummarize({required String text});

  Stream<String> streamTranslate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  });
}
