import 'dart:async';

class SearchQuery {
  final String rawQuery;
  final String normalizedQuery;
  final Set<SearchFilter> filters;
  final SearchIntent? intent;

  const SearchQuery({
    required this.rawQuery,
    required this.normalizedQuery,
    required this.filters,
    this.intent,
  });

  bool get isEmpty => rawQuery.isEmpty;
  bool get hasFilters => filters.isNotEmpty;
}

enum SearchFilter {
  recent,
  pinned,
  favorite,
  sensitive,
  code,
  link,
  email,
  image,
  text,
}

enum SearchIntent {
  find,
  findCode,
  findLink,
  findEmail,
  findFavorite,
  findRecent,
  findCategory,
}

class SearchResult {
  final String content;
  final String preview;
  final double relevanceScore;
  final String matchedField;
  final Set<String> matchedTerms;

  const SearchResult({
    required this.content,
    required this.preview,
    required this.relevanceScore,
    required this.matchedField,
    required this.matchedTerms,
  });
}

class EnhancedSearchService {
  static final EnhancedSearchService _instance =
      EnhancedSearchService._internal();
  factory EnhancedSearchService() => _instance;
  EnhancedSearchService._internal();

  static const _minQueryLength = 2;
  static const _maxResults = 100;
  static const _fuzzyThreshold = 0.6;

  List<SearchResult> search(String query, List<Map<String, dynamic>> items) {
    final searchQuery = _parseQuery(query);
    if (searchQuery.isEmpty) {
      return items
          .take(_maxResults)
          .map((item) => SearchResult(
                content: item['content'] ?? '',
                preview: _createPreview(item['content'] ?? ''),
                relevanceScore: 1.0,
                matchedField: 'content',
                matchedTerms: {},
              ))
          .toList();
    }

    final results = <SearchResult>[];

    for (final item in items) {
      final result = _scoreItem(item, searchQuery);
      if (result != null && result.relevanceScore >= _fuzzyThreshold) {
        results.add(result);
      }
    }

    results.sort((a, b) => b.relevanceScore.compareTo(a.relevanceScore));

    return results.take(_maxResults).toList();
  }

  SearchQuery _parseQuery(String query) {
    final normalized = query.trim().toLowerCase();
    final filters = <SearchFilter>{};
    SearchIntent? intent;

    if (normalized.isEmpty) {
      return SearchQuery(
        rawQuery: query,
        normalizedQuery: normalized,
        filters: filters,
        intent: intent,
      );
    }

    if (normalized.contains('last copied code') ||
        normalized.contains('code')) {
      filters.add(SearchFilter.code);
      intent = SearchIntent.findCode;
    }
    if (normalized.contains('last copied link') ||
        normalized.contains('link')) {
      filters.add(SearchFilter.link);
      intent = SearchIntent.findLink;
    }
    if (normalized.contains('last copied email') ||
        normalized.contains('email')) {
      filters.add(SearchFilter.email);
      intent = SearchIntent.findEmail;
    }
    if (normalized.contains('favorite')) {
      filters.add(SearchFilter.favorite);
      intent = SearchIntent.findFavorite;
    }
    if (normalized.contains('recent') || normalized.contains('last 24')) {
      filters.add(SearchFilter.recent);
      intent = SearchIntent.findRecent;
    }
    if (normalized.contains('sensitive') || normalized.contains('password')) {
      filters.add(SearchFilter.sensitive);
    }

    return SearchQuery(
      rawQuery: query,
      normalizedQuery: normalized,
      filters: filters,
      intent: intent,
    );
  }

  SearchResult? _scoreItem(Map<String, dynamic> item, SearchQuery query) {
    double score = 0.0;
    final matchedTerms = <String>{};
    String matchedField = 'content';

    final content = (item['content'] as String?) ?? '';
    final searchable = content.toLowerCase();

    if (query.filters.contains(SearchFilter.code) &&
        (item['type'] as String?) == 'code') {
      score += 0.5;
    }
    if (query.filters.contains(SearchFilter.link) &&
        (item['type'] as String?) == 'link') {
      score += 0.5;
    }
    if (query.filters.contains(SearchFilter.email) &&
        (item['type'] as String?) == 'email') {
      score += 0.5;
    }
    if (query.filters.contains(SearchFilter.favorite) &&
        item['is_favorite'] == 1) {
      score += 0.5;
    }
    if (query.filters.contains(SearchFilter.pinned) && item['is_pinned'] == 1) {
      score += 0.5;
    }
    if (query.filters.contains(SearchFilter.sensitive) &&
        item['is_sensitive'] == 1) {
      score += 0.5;
    }

    if (query.normalizedQuery.length >= _minQueryLength) {
      final terms = query.normalizedQuery.split(' ');
      for (final term in terms) {
        if (term.length < _minQueryLength) continue;

        if (searchable.contains(term)) {
          score += 0.3;
          matchedTerms.add(term);
        } else {
          final fuzzyScore = _fuzzyMatch(term, searchable);
          if (fuzzyScore >= _fuzzyThreshold) {
            score += fuzzyScore * 0.2;
            matchedTerms.add(term);
          }
        }
      }
    }

    if (score >= _fuzzyThreshold) {
      return SearchResult(
        content: content,
        preview: _createPreview(content),
        relevanceScore: score,
        matchedField: matchedField,
        matchedTerms: matchedTerms,
      );
    }

    return null;
  }

  double _fuzzyMatch(String pattern, String text) {
    if (text.isEmpty || pattern.isEmpty) return 0.0;
    if (text.contains(pattern)) return 1.0;

    final patternChars = pattern.split('');
    final textChars = text.split('');
    int matches = 0;
    int patternIndex = 0;

    for (int i = 0;
        i < textChars.length && patternIndex < patternChars.length;
        i++) {
      if (textChars[i] == patternChars[patternIndex]) {
        matches++;
        patternIndex++;
      }
    }

    return matches / patternChars.length;
  }

  String _createPreview(String content, {int maxLength = 140}) {
    if (content.length <= maxLength) return content;
    return '${content.substring(0, maxLength - 3)}...';
  }
}

class CategoryManager {
  static final CategoryManager _instance = CategoryManager._internal();
  factory CategoryManager() => _instance;
  CategoryManager._internal();

  static const defaultCategories = [
    'All',
    'Work',
    'Personal',
    'Code',
    'Media',
    'General',
  ];

  final _customCategories = <String>{};

  List<String> get allCategories =>
      [...defaultCategories, ..._customCategories];

  void addCategory(String category) {
    if (category.isNotEmpty) {
      _customCategories.add(category);
    }
  }

  void removeCategory(String category) {
    _customCategories.remove(category);
  }

  String inferCategory(String content, String type) {
    if (type == 'image') return 'Media';
    if (type == 'link') return 'Work';
    if (type == 'email') return 'Work';
    if (type == 'code') return 'Code';

    final patterns = {
      'Work': [
        r'(meeting|project|client|deadline|email|submission|report)',
        r'^(http|www)',
        r'^[\w\-.]+@[\w\-.]+',
      ],
      'Code': [
        r'(function|class|const|let|var|import|export|def|fn|pub)',
        r'(=>|->|{|})',
        r'(SELECT|INSERT|UPDATE|DELETE)',
      ],
      'Personal': [
        r'(personal|home|family|friend)',
      ],
    };

    final lowerContent = content.toLowerCase();
    for (final entry in patterns.entries) {
      for (final pattern in entry.value) {
        if (RegExp(pattern, caseSensitive: false).hasMatch(lowerContent)) {
          return entry.key;
        }
      }
    }

    return 'General';
  }
}

class TemplateService {
  static final TemplateService _instance = TemplateService._internal();
  factory TemplateService() => _instance;
  TemplateService._internal();

  final Map<String, String> _templates = {
    'Email Signature': 'Best regards,\nMaruf Sharia\nMaya Team',
    'Office Address': 'Maya Labs, Dhaka, Bangladesh',
    'Follow-up Reply':
        'Thanks for the update. I will review and get back shortly.',
    'Daily Standup': 'Yesterday: ...\nToday: ...\nBlockers: ...',
    'Meeting Notes':
        '## Meeting Notes\n\n### Agenda\n-\n\n### Discussion Points\n-\n\n### Action Items\n- [ ]\n\n### Next Steps\n- ',
  };

  List<Map<String, String>> get templates => _templates.entries
      .map((e) => {'name': e.key, 'content': e.value})
      .toList();

  void addTemplate(String name, String content) {
    _templates[name] = content;
  }

  void updateTemplate(String name, String content) {
    _templates[name] = content;
  }

  void deleteTemplate(String name) {
    _templates.remove(name);
  }

  String? getTemplate(String name) => _templates[name];
}

class SmartPasteService {
  static final SmartPasteService _instance = SmartPasteService._internal();
  factory SmartPasteService() => _instance;
  SmartPasteService._internal();

  Future<String> processBeforePaste(String content) async {
    var processed = content.trim();

    processed = _normalizeWhitespace(processed);
    processed = _fixCommonIssues(processed);

    return processed;
  }

  String _normalizeWhitespace(String text) {
    return text.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
  }

  String _fixCommonIssues(String text) {
    var fixed = text;

    fixed = fixed.replaceAll('``', '`');
    fixed = fixed.replaceAll(',,', ',');

    if (fixed.contains('http') && !fixed.contains('://')) {
      fixed = fixed.replaceAll('http', 'http://');
    }

    return fixed;
  }

  Map<String, String> analyzeBeforePaste(String content) {
    final analysis = <String, String>{};

    analysis['type'] = _detectType(content);
    analysis['category'] =
        CategoryManager().inferCategory(content, analysis['type'] ?? 'text');
    analysis['isSensitive'] = _containsSensitiveData(content).toString();
    analysis['charCount'] = content.length.toString();
    analysis['wordCount'] = content.split(RegExp(r'\s+')).length.toString();
    analysis['lineCount'] = content.split('\n').length.toString();

    return analysis;
  }

  String _detectType(String content) {
    final trimmed = content.trim();

    if (RegExp(r'\.(png|jpe?g|bmp|gif|webp)$', caseSensitive: false)
        .hasMatch(trimmed)) {
      return 'image';
    }
    if (RegExp(r'^https?://|www\.', caseSensitive: false).hasMatch(trimmed)) {
      return 'link';
    }
    if (RegExp(r'^[\w\-.]+@[\w\-.]+\.[A-Za-z]{2,}$').hasMatch(trimmed)) {
      return 'email';
    }
    if (RegExp(
      r'(class\s+\w+|function\s+\w+|=>|import\s+|const\s+|let\s+|var\s+|def\s+\w+|fn\s+\w+|pub\s+fn|SELECT\s+\*|<\/?\w+>)',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return 'code';
    }

    return 'text';
  }

  bool _containsSensitiveData(String content) {
    final patterns = [
      r'\b\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4}\b',
      r'\b\d{6}\b',
      r'(?i)(password|otp|cvv|secret|token|api[_-]?key|auth|bearer)',
    ];

    for (final pattern in patterns) {
      if (RegExp(pattern).hasMatch(content)) {
        return true;
      }
    }

    return false;
  }
}
