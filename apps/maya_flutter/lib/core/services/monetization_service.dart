import 'dart:async';

enum SubscriptionTier {
  free,
  pro,
  business,
}

enum Feature {
  clipboardHistory,
  unlimitedHistory,
  cloudSync,
  aiRewrite,
  aiSummarize,
  aiTranslate,
  voiceInput,
  ruleEngine,
  plugins,
  secureVault,
  biometricLock,
  otpAutoDelete,
  teamManagement,
  adminConsole,
  prioritySupport,
  customBranding,
}

class FeatureGate {
  static Map<SubscriptionTier, Set<Feature>> get tierFeatures => {
        SubscriptionTier.free: {
          Feature.clipboardHistory,
          Feature.aiRewrite,
          Feature.aiSummarize,
          Feature.aiTranslate,
          Feature.voiceInput,
        },
        SubscriptionTier.pro: {
          Feature.clipboardHistory,
          Feature.unlimitedHistory,
          Feature.cloudSync,
          Feature.aiRewrite,
          Feature.aiSummarize,
          Feature.aiTranslate,
          Feature.voiceInput,
          Feature.ruleEngine,
          Feature.plugins,
          Feature.secureVault,
          Feature.biometricLock,
        },
        SubscriptionTier.business: {
          Feature.clipboardHistory,
          Feature.unlimitedHistory,
          Feature.cloudSync,
          Feature.aiRewrite,
          Feature.aiSummarize,
          Feature.aiTranslate,
          Feature.voiceInput,
          Feature.ruleEngine,
          Feature.plugins,
          Feature.secureVault,
          Feature.biometricLock,
          Feature.otpAutoDelete,
          Feature.teamManagement,
          Feature.adminConsole,
          Feature.prioritySupport,
          Feature.customBranding,
        },
      };

  static bool isAvailable(Feature feature, SubscriptionTier tier) {
    return tierFeatures[tier]!.contains(feature);
  }

  static SubscriptionTier getTier(String tierName) {
    switch (tierName.toLowerCase()) {
      case 'pro':
        return SubscriptionTier.pro;
      case 'business':
        return SubscriptionTier.business;
      default:
        return SubscriptionTier.free;
    }
  }
}

class Subscription {
  final String id;
  final SubscriptionTier tier;
  final DateTime startDate;
  final DateTime? expiryDate;
  final bool isActive;
  final String? paymentMethodId;

  const Subscription({
    required this.id,
    required this.tier,
    required this.startDate,
    this.expiryDate,
    this.isActive = true,
    this.paymentMethodId,
  });

  bool get isExpired =>
      expiryDate != null && DateTime.now().isAfter(expiryDate!);

  bool get isValid => isActive && !isExpired;

  Subscription copyWith({
    String? id,
    SubscriptionTier? tier,
    DateTime? startDate,
    DateTime? expiryDate,
    bool? isActive,
    String? paymentMethodId,
  }) {
    return Subscription(
      id: id ?? this.id,
      tier: tier ?? this.tier,
      startDate: startDate ?? this.startDate,
      expiryDate: expiryDate ?? this.expiryDate,
      isActive: isActive ?? this.isActive,
      paymentMethodId: paymentMethodId ?? this.paymentMethodId,
    );
  }
}

class SubscriptionService {
  static final SubscriptionService _instance = SubscriptionService._internal();
  factory SubscriptionService() => _instance;
  SubscriptionService._internal();

  Subscription? _currentSubscription;
  final _subscriptionController = StreamController<Subscription?>.broadcast();

  Stream<Subscription?> get subscriptionStream =>
      _subscriptionController.stream;

  Subscription? get currentSubscription => _currentSubscription;
  SubscriptionTier get currentTier =>
      _currentSubscription?.tier ?? SubscriptionTier.free;
  bool get isPro => currentTier == SubscriptionTier.pro;
  bool get isBusiness => currentTier == SubscriptionTier.business;
  bool get isFree => currentTier == SubscriptionTier.free;
  bool get canAccess => _currentSubscription?.isValid ?? true;

  bool hasFeature(Feature feature) {
    return FeatureGate.isAvailable(feature, currentTier);
  }

  Future<void> checkSubscription() async {
    _subscriptionController.add(_currentSubscription);
  }

  Future<bool> upgrade(SubscriptionTier tier) async {
    return true;
  }

  Future<bool> cancel() async {
    if (_currentSubscription != null) {
      _currentSubscription = _currentSubscription!.copyWith(isActive: false);
      _subscriptionController.add(_currentSubscription);
    }
    return true;
  }

  void setSubscription(Subscription? subscription) {
    _currentSubscription = subscription;
    _subscriptionController.add(subscription);
  }

  void dispose() {
    _subscriptionController.close();
  }
}

class UsageTracker {
  static final UsageTracker _instance = UsageTracker._internal();
  factory UsageTracker() => _instance;
  UsageTracker._internal();

  final Map<String, int> _usage = {};

  int getClipboardUsage() => _usage['clipboard'] ?? 0;
  int getAiUsage() => _usage['ai'] ?? 0;
  int getSyncUsage() => _usage['sync'] ?? 0;

  bool isWithinLimit(String feature, int limit) {
    return _usage[feature]! < limit;
  }

  void increment(String feature, [int amount = 1]) {
    _usage[feature] = (_usage[feature] ?? 0) + amount;
  }

  void reset() {
    _usage.clear();
  }

  Map<String, int> get allUsage => Map.unmodifiable(_usage);
}

class PricingPlan {
  final String id;
  final String name;
  final String description;
  final double monthlyPrice;
  final double yearlyPrice;
  final int? historyLimit;
  final bool aiUnlimited;
  final bool cloudSync;
  final bool prioritySupport;
  final List<String> features;

  const PricingPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.monthlyPrice,
    required this.yearlyPrice,
    this.historyLimit,
    this.aiUnlimited = false,
    this.cloudSync = false,
    this.prioritySupport = false,
    this.features = const [],
  });

  double get yearlyMonthlyEquivalent => yearlyPrice / 12;
  double get savingsPercent =>
      ((monthlyPrice * 12 - yearlyPrice) / (monthlyPrice * 12) * 100)
          .roundToDouble();

  static const List<PricingPlan> plans = [
    PricingPlan(
      id: 'free',
      name: 'Free',
      description: 'Perfect for personal use',
      monthlyPrice: 0,
      yearlyPrice: 0,
      historyLimit: 200,
      features: [
        '200 clipboard history',
        'Basic AI features',
        'Voice input',
      ],
    ),
    PricingPlan(
      id: 'pro',
      name: 'Pro',
      description: 'For power users',
      monthlyPrice: 4.99,
      yearlyPrice: 49.99,
      historyLimit: null,
      aiUnlimited: true,
      cloudSync: true,
      features: [
        'Unlimited history',
        'Cloud sync',
        'AI unlimited',
        'Rule engine',
        'Plugins',
        'Secure vault',
        'Biometric lock',
      ],
    ),
    PricingPlan(
      id: 'business',
      name: 'Business',
      description: 'For teams',
      monthlyPrice: 9.99,
      yearlyPrice: 99.99,
      aiUnlimited: true,
      cloudSync: true,
      prioritySupport: true,
      features: [
        'Everything in Pro',
        'Team management',
        'Admin console',
        'Priority support',
        'Custom branding',
        'OTP auto-delete',
      ],
    ),
  ];
}

class PaymentService {
  static final PaymentService _instance = PaymentService._internal();
  factory PaymentService() => _instance;
  PaymentService._internal();

  Future<String?> createCheckoutSession(String planId) async {
    return 'session_$planId';
  }

  Future<bool> validateReceipt(String? receipt) async {
    return true;
  }

  Future<String?> getProductId(String platform) async {
    return 'maya_$platform';
  }
}

class FeatureGatingService {
  static final FeatureGatingService _instance =
      FeatureGatingService._internal();
  factory FeatureGatingService() => _instance;
  FeatureGatingService._internal();

  final _blockedFeatures = <Feature>{};

  bool canAccess(Feature feature) {
    final subscriptionService = SubscriptionService();
    return subscriptionService.hasFeature(feature);
  }

  void requireFeature(Feature feature) {
    if (!canAccess(feature)) {
      throw FeatureNotAvailableException(feature);
    }
  }

  void enforceFeatureGate(Feature feature, void Function() callback) {
    if (canAccess(feature)) {
      callback();
    }
  }

  FeatureAccessResult checkAccess(Feature feature) {
    final subscriptionService = SubscriptionService();
    if (subscriptionService.hasFeature(feature)) {
      return FeatureAccessResult.granted;
    }
    return FeatureAccessResult.denied;
  }

  void dispose() {}
}

enum FeatureAccessResult {
  granted,
  denied,
  trialExpired,
}

class FeatureNotAvailableException implements Exception {
  final Feature feature;

  const FeatureNotAvailableException(this.feature);

  @override
  String toString() => 'Feature ${feature.name} is not available in your tier';
}
