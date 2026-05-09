abstract class AiService {
  Future<String> rewrite(String text, {String tone = 'improve'});
  Future<String> summarize(String text);
  Future<String> translate(String text,
      {String from = 'auto', String to = 'en'});
}
