/// Lightweight word suggestion engine for the smart keyboard.

class KeyboardSuggestionEngine {
  static const List<String> _englishSuggestions = [
    'the',
    'and',
    'to',
    'of',
    'for',
    'with',
    'you',
    'your',
    'please',
    'thanks',
    'hello',
    'today',
    'keyboard',
    'voice',
    'message',
    'write',
    'send',
    'open',
    'close',
    'help',
  ];

  static const List<String> _banglaSuggestions = [
    'আমি',
    'আপনি',
    'আমরা',
    'করা',
    'হবে',
    'হয়',
    'একটি',
    'জন্য',
    'বাংলা',
    'ভয়েস',
    'কীবোর্ড',
    'আজ',
    'ধন্যবাদ',
    'দয়া',
    'করুন',
  ];

  static const List<String> _banglishSuggestions = [
    'ami',
    'apni',
    'amra',
    'kore',
    'hobe',
    'hoy',
    'ekti',
    'jonyo',
    'bangla',
    'voice',
    'keyboard',
    'aj',
    'dhonnobad',
    'doya',
    'korun',
  ];

  static List<String> suggest({
    required String text,
    required String language,
    int maxSuggestions = 3,
    List<String> customWords = const [],
  }) {
    final normalizedLanguage = language.toLowerCase();
    final baseSource = switch (normalizedLanguage) {
      'bn' => _banglaSuggestions,
      'bn-phonetic' => _banglishSuggestions,
      _ => _englishSuggestions,
    };

    final source = _mergeUnique(customWords, baseSource);

    final trimmed = text.trimRight();
    final trailingSpace = text.isNotEmpty && text.endsWith(' ');
    final lastWord = _extractLastWord(trimmed);

    final candidates = <String>[];
    if (trailingSpace || lastWord.isEmpty) {
      candidates.addAll(source);
    } else {
      candidates.addAll(source.where(
          (word) => word.toLowerCase().startsWith(lastWord.toLowerCase())));
      if (candidates.isEmpty) {
        candidates.addAll(source.where(
            (word) => word.toLowerCase().contains(lastWord.toLowerCase())));
      }
      if (candidates.isEmpty) {
        candidates.addAll(source);
      }
    }

    final unique = <String>[];
    for (final candidate in candidates) {
      if (!unique.contains(candidate)) {
        unique.add(candidate);
      }
      if (unique.length >= maxSuggestions) {
        break;
      }
    }
    return unique;
  }

  static List<String> _mergeUnique(List<String> first, List<String> second) {
    final merged = <String>[];
    for (final word in [...first, ...second]) {
      final trimmed = word.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (!merged
          .any((existing) => existing.toLowerCase() == trimmed.toLowerCase())) {
        merged.add(trimmed);
      }
    }
    return merged;
  }

  static String _extractLastWord(String text) {
    final match = RegExp(r'([\p{L}\p{N}_-]+)$', unicode: true).firstMatch(text);
    return match?.group(1) ?? '';
  }
}
