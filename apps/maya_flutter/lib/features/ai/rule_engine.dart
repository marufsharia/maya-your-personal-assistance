import 'dart:async';

enum TriggerType {
  clipboardCapture,
  contentMatch,
  timeOfDay,
  appFocus,
  keyboardShortcut,
  voiceCommand,
  aiSuggestion,
}

enum ConditionType {
  contains,
  startsWith,
  endsWith,
  regex,
  typeEquals,
  categoryEquals,
  sourceEquals,
  lengthGreaterThan,
  lengthLessThan,
  isSensitive,
  isEmpty,
}

enum ActionType {
  autoCategorize,
  autoTag,
  autoTranslate,
  autoSummarize,
  aiRewrite,
  notification,
  soundAlert,
  autoPin,
  autoFavorite,
  excludeFromHistory,
  sendToPlugin,
  customWebhook,
}

class Trigger {
  final String id;
  final TriggerType type;
  final Map<String, dynamic> config;

  const Trigger({
    required this.id,
    required this.type,
    this.config = const {},
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'config': config,
      };

  factory Trigger.fromJson(Map<String, dynamic> json) => Trigger(
        id: json['id'] as String,
        type: TriggerType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => TriggerType.clipboardCapture,
        ),
        config: json['config'] as Map<String, dynamic>? ?? {},
      );

  bool matches(dynamic context) {
    switch (type) {
      case TriggerType.clipboardCapture:
        return true;
      case TriggerType.contentMatch:
        final content = context?.toString() ?? '';
        final pattern = config['pattern'] as String? ?? '';
        if (config['useRegex'] == true) {
          return RegExp(pattern).hasMatch(content);
        }
        return content.contains(pattern);
      default:
        return false;
    }
  }
}

class Condition {
  final String id;
  final ConditionType type;
  final String value;
  final bool isNegated;

  const Condition({
    required this.id,
    required this.type,
    required this.value,
    this.isNegated = false,
  });

  bool evaluate(String content) {
    final result = switch (type) {
      ConditionType.contains =>
        content.toLowerCase().contains(value.toLowerCase()),
      ConditionType.startsWith =>
        content.toLowerCase().startsWith(value.toLowerCase()),
      ConditionType.endsWith =>
        content.toLowerCase().endsWith(value.toLowerCase()),
      ConditionType.regex => RegExp(value).hasMatch(content),
      ConditionType.lengthGreaterThan => content.length > int.parse(value),
      ConditionType.lengthLessThan => content.length < int.parse(value),
      ConditionType.isSensitive => _detectSensitive(content),
      ConditionType.isEmpty => content.trim().isEmpty,
      ConditionType.typeEquals => (content == value),
      ConditionType.categoryEquals =>
        content.toLowerCase() == value.toLowerCase(),
      ConditionType.sourceEquals => content == value,
    };

    return isNegated ? !result : result;
  }

  bool _detectSensitive(String content) {
    final patterns = [
      r'\b\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4}\b',
      r'\b\d{6}\b',
      r'(?i)(password|otp|cvv|secret|token)',
    ];
    for (final p in patterns) {
      if (RegExp(p).hasMatch(content)) return true;
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'value': value,
        'is_negated': isNegated,
      };
}

class RuleAction {
  final String id;
  final ActionType type;
  final Map<String, dynamic> config;

  const RuleAction({
    required this.id,
    required this.type,
    this.config = const {},
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'config': config,
      };
}

class Rule {
  final String id;
  final String name;
  final bool enabled;
  final Trigger? trigger;
  final List<Condition> conditions;
  final List<RuleAction> actions;
  final int priority;
  final DateTime? lastTriggered;
  final int executionCount;

  const Rule({
    required this.id,
    required this.name,
    this.enabled = true,
    this.trigger,
    this.conditions = const [],
    this.actions = const [],
    this.priority = 0,
    this.lastTriggered,
    this.executionCount = 0,
  });

  Rule copyWith({
    String? id,
    String? name,
    bool? enabled,
    Trigger? trigger,
    List<Condition>? conditions,
    List<RuleAction>? actions,
    int? priority,
    DateTime? lastTriggered,
    int? executionCount,
  }) {
    return Rule(
      id: id ?? this.id,
      name: name ?? this.name,
      enabled: enabled ?? this.enabled,
      trigger: trigger ?? this.trigger,
      conditions: conditions ?? this.conditions,
      actions: actions ?? this.actions,
      priority: priority ?? this.priority,
      lastTriggered: lastTriggered ?? this.lastTriggered,
      executionCount: executionCount ?? this.executionCount,
    );
  }

  bool evaluate(String content) {
    if (!enabled) return false;

    if (trigger != null && !trigger!.matches(content)) {
      return false;
    }

    if (conditions.isEmpty) return true;

    return conditions.every((c) => c.evaluate(content));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'enabled': enabled,
        'trigger': trigger?.toJson(),
        'conditions': conditions.map((c) => c.toJson()).toList(),
        'actions': actions.map((a) => a.toJson()).toList(),
        'priority': priority,
        'last_triggered': lastTriggered?.toIso8601String(),
        'execution_count': executionCount,
      };
}

class RuleEngine {
  static final RuleEngine _instance = RuleEngine._internal();
  factory RuleEngine() => _instance;
  RuleEngine._internal();

  final Map<String, Rule> _rules = {};
  final _executionController = StreamController<RuleExecution>.broadcast();

  Stream<RuleExecution> get executionStream => _executionController.stream;

  List<Rule> get rules =>
      _rules.values.toList()..sort((a, b) => b.priority.compareTo(a.priority));

  List<Rule> get enabledRules => _rules.values.where((r) => r.enabled).toList();

  void addRule(Rule rule) {
    _rules[rule.id] = rule;
  }

  void updateRule(Rule rule) {
    _rules[rule.id] = rule;
  }

  void removeRule(String id) {
    _rules.remove(id);
  }

  void toggleRule(String id, bool enabled) {
    final rule = _rules[id];
    if (rule != null) {
      _rules[id] = rule.copyWith(enabled: enabled);
    }
  }

  Future<List<RuleExecution>> evaluate(String content) async {
    final executions = <RuleExecution>[];

    for (final rule in enabledRules) {
      if (rule.evaluate(content)) {
        final execution = await executeRule(rule, content);
        executions.add(execution);
      }
    }

    return executions;
  }

  Future<RuleExecution> executeRule(Rule rule, String content) async {
    final now = DateTime.now();
    final results = <String, dynamic>{};

    for (final action in rule.actions) {
      results[action.id] = await _executeAction(action, content);
    }

    final execution = RuleExecution(
      ruleId: rule.id,
      ruleName: rule.name,
      content: content,
      executedAt: now,
      results: results,
    );

    _executionController.add(execution);

    _rules[rule.id] = rule.copyWith(
      lastTriggered: now,
      executionCount: rule.executionCount + 1,
    );

    return execution;
  }

  Future<dynamic> _executeAction(RuleAction action, String content) async {
    switch (action.type) {
      case ActionType.autoCategorize:
        return _autoCategorize(content);
      case ActionType.autoTag:
        return _autoTag(content);
      case ActionType.autoPin:
        return true;
      case ActionType.autoFavorite:
        return false;
      case ActionType.excludeFromHistory:
        return _detectSensitive(content);
      case ActionType.notification:
        return {'sent': true};
      default:
        return null;
    }
  }

  String _autoCategorize(String content) {
    final patterns = {
      'Work': ['http', 'www', '@', 'client', 'meeting'],
      'Code': ['function', 'class', 'const', 'def ', 'import'],
      'Personal': ['personal', 'home', 'family'],
    };

    for (final entry in patterns.entries) {
      for (final pattern in entry.value) {
        if (content.toLowerCase().contains(pattern)) {
          return entry.key;
        }
      }
    }

    return 'General';
  }

  List<String> _autoTag(String content) {
    final tags = <String>[];

    if (content.contains('@')) tags.add('has-email');
    if (RegExp(r'https?://').hasMatch(content)) tags.add('has-link');
    if (RegExp(r'\d{4,}').hasMatch(content)) tags.add('has-numbers');
    if (_detectSensitive(content)) tags.add('sensitive');

    return tags;
  }

  bool _detectSensitive(String content) {
    final patterns = [
      r'\b\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4}\b',
      r'\b\d{6}\b',
      r'(?i)(password|otp|cvv|secret|token)',
    ];
    for (final p in patterns) {
      if (RegExp(p).hasMatch(content)) return true;
    }
    return false;
  }

  Rule? getRule(String id) => _rules[id];

  void dispose() {
    _executionController.close();
  }
}

class RuleExecution {
  final String ruleId;
  final String ruleName;
  final String content;
  final DateTime executedAt;
  final Map<String, dynamic> results;

  const RuleExecution({
    required this.ruleId,
    required this.ruleName,
    required this.content,
    required this.executedAt,
    this.results = const {},
  });
}

class ContextAwareAI {
  static final ContextAwareAI _instance = ContextAwareAI._internal();
  factory ContextAwareAI() => _instance;
  ContextAwareAI._internal();

  final Map<String, dynamic> _context = {};

  void updateContext(String key, dynamic value) {
    _context[key] = value;
  }

  Map<String, dynamic> get fullContext => Map.unmodifiable(_context);

  Future<List<AISuggestion>> getSuggestions(String content) async {
    final suggestions = <AISuggestion>[];

    final contextScore = _calculateContextScore(content);
    if (contextScore > 0.7) {
      suggestions.add(AISuggestion(
        id: 'smart-categorize',
        title: 'Auto-categorize',
        description:
            'Based on your recent work, this should be: ${_inferCategory()}',
        confidence: contextScore,
        action: AISuggestionAction.autoCategorize,
      ));
    }

    final sentimentScore = _analyzeSentiment(content);
    if (sentimentScore != 0) {
      suggestions.add(AISuggestion(
        id: 'sentiment-detect',
        title: 'Sentiment Detected',
        description:
            sentimentScore > 0 ? 'Positive tone detected' : 'Neutral tone',
        confidence: sentimentScore.abs(),
        action: AISuggestionAction.none,
      ));
    }

    if (_detectSensitive(content)) {
      suggestions.add(const AISuggestion(
        id: 'sensitive-warning',
        title: 'Sensitive Data',
        description: 'This content may contain sensitive information',
        confidence: 0.95,
        action: AISuggestionAction.markSensitive,
      ));
    }

    return suggestions;
  }

  double _calculateContextScore(String content) {
    final recentCategories =
        _context['recent_categories'] as List<String>? ?? [];
    if (recentCategories.isEmpty) return 0.0;

    final lastCategory = recentCategories.last;
    double score = 0.0;

    if (content.toLowerCase().contains(lastCategory.toLowerCase())) {
      score = 0.8;
    }

    return score;
  }

  String _inferCategory() {
    final recentCategories =
        _context['recent_categories'] as List<String>? ?? [];
    final frequency = <String, int>{};

    for (final c in recentCategories) {
      frequency[c] = (frequency[c] ?? 0) + 1;
    }

    if (frequency.isEmpty) return 'Personal';

    return frequency.entries.reduce((a, b) => a.value > b.value ? a : b).key;
  }

  double _analyzeSentiment(String content) {
    final positive = ['thank', 'great', 'awesome', 'love', 'excellent', 'good'];
    final negative = ['bad', 'hate', 'terrible', 'awful', 'poor'];

    double score = 0.0;
    final lower = content.toLowerCase();

    for (final word in positive) {
      if (lower.contains(word)) score += 0.2;
    }
    for (final word in negative) {
      if (lower.contains(word)) score -= 0.2;
    }

    return score.clamp(-1.0, 1.0);
  }

  bool _detectSensitive(String content) {
    final patterns = [
      r'\b\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4}\b',
      r'\b\d{6}\b',
    ];
    for (final p in patterns) {
      if (RegExp(p).hasMatch(content)) return true;
    }
    return false;
  }
}

enum AISuggestionAction {
  none,
  autoCategorize,
  autoTag,
  autoSummarize,
  aiRewrite,
  markSensitive,
}

class AISuggestion {
  final String id;
  final String title;
  final String description;
  final double confidence;
  final AISuggestionAction action;

  const AISuggestion({
    required this.id,
    required this.title,
    required this.description,
    required this.confidence,
    required this.action,
  });
}
