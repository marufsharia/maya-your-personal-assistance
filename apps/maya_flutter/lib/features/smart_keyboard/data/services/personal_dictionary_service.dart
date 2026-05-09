import 'package:shared_preferences/shared_preferences.dart';

class PersonalDictionaryService {
  static const String _storageKey = 'smart_keyboard_personal_dictionary';

  Future<List<String>> loadWords() async {
    final prefs = await SharedPreferences.getInstance();
    final words = prefs.getStringList(_storageKey) ?? const <String>[];
    return _normalizeWords(words);
  }

  Future<List<String>> addWord(String word) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) {
      return loadWords();
    }

    final words = await loadWords();
    if (!words
        .any((existing) => existing.toLowerCase() == trimmed.toLowerCase())) {
      words.add(trimmed);
      await _saveWords(words);
    }
    return loadWords();
  }

  Future<List<String>> removeWord(String word) async {
    final target = word.trim().toLowerCase();
    final words = await loadWords();
    words.removeWhere((existing) => existing.toLowerCase() == target);
    await _saveWords(words);
    return loadWords();
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _saveWords(List<String> words) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_storageKey, _normalizeWords(words));
  }

  List<String> _normalizeWords(List<String> words) {
    final result = <String>[];
    for (final word in words) {
      final trimmed = word.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      if (!result
          .any((existing) => existing.toLowerCase() == trimmed.toLowerCase())) {
        result.add(trimmed);
      }
    }
    result.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return result;
  }
}
