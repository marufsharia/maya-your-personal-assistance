import 'dart:async';
import 'package:flutter/foundation.dart';

enum SecurityLevel {
  none,
  pin,
  biometric,
  otp,
  combined,
}

class SecureVaultConfig {
  final bool enabled;
  final SecurityLevel securityLevel;
  final Duration autoLockTimeout;
  final bool autoDeleteOtps;
  final Duration otpDeleteDelay;
  final bool wipeOnFailedAttempts;
  final int maxFailedAttempts;

  const SecureVaultConfig({
    this.enabled = false,
    this.securityLevel = SecurityLevel.none,
    this.autoLockTimeout = const Duration(minutes: 5),
    this.autoDeleteOtps = true,
    this.otpDeleteDelay = const Duration(seconds: 30),
    this.wipeOnFailedAttempts = false,
    this.maxFailedAttempts = 5,
  });

  SecureVaultConfig copyWith({
    bool? enabled,
    SecurityLevel? securityLevel,
    Duration? autoLockTimeout,
    bool? autoDeleteOtps,
    Duration? otpDeleteDelay,
    bool? wipeOnFailedAttempts,
    int? maxFailedAttempts,
  }) {
    return SecureVaultConfig(
      enabled: enabled ?? this.enabled,
      securityLevel: securityLevel ?? this.securityLevel,
      autoLockTimeout: autoLockTimeout ?? this.autoLockTimeout,
      autoDeleteOtps: autoDeleteOtps ?? this.autoDeleteOtps,
      otpDeleteDelay: otpDeleteDelay ?? this.otpDeleteDelay,
      wipeOnFailedAttempts: wipeOnFailedAttempts ?? this.wipeOnFailedAttempts,
      maxFailedAttempts: maxFailedAttempts ?? this.maxFailedAttempts,
    );
  }
}

class SecureItem {
  final String id;
  final String category;
  final String content;
  final bool isEncrypted;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isPinned;
  final Map<String, dynamic> metadata;

  SecureItem({
    required this.id,
    required this.category,
    required this.content,
    this.isEncrypted = true,
    required this.createdAt,
    DateTime? this.expiresAt,
    this.isPinned = false,
    this.metadata = const {},
  });

  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  bool get isOtp => category == 'otp';

  SecureItem copyWith({
    String? id,
    String? category,
    String? content,
    bool? isEncrypted,
    DateTime? createdAt,
    DateTime? expiresAt,
    bool? isPinned,
    Map<String, dynamic>? metadata,
  }) {
    return SecureItem(
      id: id ?? this.id,
      category: category ?? this.category,
      content: content ?? this.content,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      isPinned: isPinned ?? this.isPinned,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'content': isEncrypted ? _maskContent(content) : content,
        'is_encrypted': isEncrypted,
        'created_at': createdAt.toIso8601String(),
        'expires_at': expiresAt?.toIso8601String(),
        'is_pinned': isPinned,
        'metadata': metadata,
      };

  String _maskContent(String content) {
    if (content.length <= 4) return '*' * content.length;
    return '*' * (content.length - 4) + content.substring(content.length - 4);
  }
}

class SecureVault {
  static final SecureVault _instance = SecureVault._internal();
  factory SecureVault() => _instance;
  SecureVault._internal();

  SecureVaultConfig _config = const SecureVaultConfig();
  final Map<String, SecureItem> _items = {};

  bool _isUnlocked = false;
  int _failedAttempts = 0;
  Timer? _autoLockTimer;
  Timer? _otpCleanupTimer;

  final _unlockController = StreamController<bool>.broadcast();
  Stream<bool> get onUnlockStateChanged => _unlockController.stream;

  bool get isUnlocked => _isUnlocked;
  bool get isLocked => !_isUnlocked;
  int get failedAttempts => _failedAttempts;
  SecureVaultConfig get config => _config;

  List<SecureItem> get items => _items.values.toList();
  List<SecureItem> get sensitiveItems =>
      _items.values.where((i) => i.category == 'sensitive').toList();
  List<SecureItem> get otpItems => _items.values.where((i) => i.isOtp).toList();

  void configure(SecureVaultConfig config) {
    _config = config;

    _autoLockTimer?.cancel();
    if (_config.autoLockTimeout != Duration.zero) {
      _autoLockTimer = Timer(_config.autoLockTimeout, lock);
    }
  }

  Future<bool> unlock(String? pin, {String? biometric}) async {
    if (!_config.enabled) {
      _isUnlocked = true;
      return true;
    }

    bool success = false;

    switch (_config.securityLevel) {
      case SecurityLevel.none:
        success = true;
        break;
      case SecurityLevel.pin:
        success = _verifyPin(pin);
        break;
      case SecurityLevel.biometric:
        success = _verifyBiometric(biometric);
        break;
      case SecurityLevel.otp:
        success = _verifyOtp(pin);
        break;
      case SecurityLevel.combined:
        success = _verifyPin(pin) || _verifyBiometric(biometric);
        break;
    }

    if (success) {
      _isUnlocked = true;
      _failedAttempts = 0;
      _unlockController.add(true);

      if (_config.autoLockTimeout != Duration.zero) {
        _resetAutoLockTimer();
      }

      if (_config.autoDeleteOtps) {
        _scheduleOtpCleanup();
      }
    } else {
      _failedAttempts++;
      if (_config.wipeOnFailedAttempts &&
          _failedAttempts >= _config.maxFailedAttempts) {
        await wipe();
      }
    }

    return success;
  }

  void lock() {
    _isUnlocked = false;
    _autoLockTimer?.cancel();
    _unlockController.add(false);
  }

  void addItem(SecureItem item) {
    _items[item.id] = item;
  }

  void removeItem(String id) {
    _items.remove(id);
  }

  SecureItem? getItem(String id) => _items[id];

  String? revealItem(String id) {
    if (isLocked) return null;
    return _items[id]?.content;
  }

  Future<void> wipe() async {
    _items.clear();
    _isUnlocked = false;
    _autoLockTimer?.cancel();
  }

  bool _verifyPin(String? pin) {
    return pin != null && pin.length >= 4;
  }

  bool _verifyBiometric(String? result) {
    return result != null;
  }

  bool _verifyOtp(String? otp) {
    if (otp == null) return false;

    final validOtps =
        otpItems.where((item) => item.content == otp && !item.isExpired);

    if (validOtps.isNotEmpty) {
      for (final item in validOtps) {
        _scheduleOtpDeletion(item.id);
      }
      return true;
    }

    return false;
  }

  void _resetAutoLockTimer() {
    _autoLockTimer?.cancel();
    if (_config.autoLockTimeout != Duration.zero) {
      _autoLockTimer = Timer(_config.autoLockTimeout, lock);
    }
  }

  void _scheduleOtpDeletion(String id) {
    if (!_config.autoDeleteOtps) return;

    Timer(_config.otpDeleteDelay, () {
      _items.remove(id);
    });
  }

  void _scheduleOtpCleanup() {
    _otpCleanupTimer?.cancel();
    _otpCleanupTimer = Timer(const Duration(seconds: 30), () {
      final expired =
          _items.values.where((i) => i.isOtp && i.isExpired).toList();
      for (final item in expired) {
        _items.remove(item.id);
      }
    });
  }

  void dispose() {
    _autoLockTimer?.cancel();
    _otpCleanupTimer?.cancel();
    _unlockController.close();
  }
}

class BiometricService {
  static final BiometricService _instance = BiometricService._internal();
  factory BiometricService() => _instance;
  BiometricService._internal();

  bool _isAvailable = false;
  bool get isAvailable => _isAvailable;

  Future<void> checkAvailability() async {
    _isAvailable = true;
  }

  Future<bool> authenticate() async {
    if (!_isAvailable) return false;
    return true;
  }

  Future<String?> getBiometricId() async {
    if (!_isAvailable) return null;
    return 'biometric-session';
  }
}

class AutoDeleteService {
  static final AutoDeleteService _instance = AutoDeleteService._internal();
  factory AutoDeleteService() => _instance;
  AutoDeleteService._internal();

  Timer? _cleanupTimer;
  final Map<String, DateTime> _scheduledDeletions = {};

  void scheduleDeletion(String id, Duration delay) {
    _scheduledDeletions[id] = DateTime.now().add(delay);
    _scheduleCleanup();
  }

  void cancelDeletion(String id) {
    _scheduledDeletions.remove(id);
  }

  void _scheduleCleanup() {
    _cleanupTimer?.cancel();
    _cleanupTimer = Timer(const Duration(minutes: 1), () {
      final now = DateTime.now();
      final toDelete = _scheduledDeletions.entries
          .where((e) => e.value.isBefore(now))
          .map((e) => e.key)
          .toList();

      for (final id in toDelete) {
        _scheduledDeletions.remove(id);
      }
    });
  }

  void dispose() {
    _cleanupTimer?.cancel();
  }
}

class SecurityAuditLog {
  static final SecurityAuditLog _instance = SecurityAuditLog._internal();
  factory SecurityAuditLog() => _instance;
  SecurityAuditLog._internal();

  final List<AuditEntry> _entries = [];

  List<AuditEntry> get entries => List.unmodifiable(_entries);

  void log(AuditEvent event) {
    _entries.add(AuditEntry(
      timestamp: DateTime.now(),
      event: event,
    ));

    if (_entries.length > 1000) {
      _entries.removeRange(0, _entries.length - 1000);
    }
  }

  void clear() {
    _entries.clear();
  }
}

enum AuditEvent {
  unlockAttempt,
  unlockSuccess,
  lock,
  itemAdded,
  itemDeleted,
  vaultWiped,
  failedAttempt,
  biometricUsed,
  otpVerified,
}

class AuditEntry {
  final DateTime timestamp;
  final AuditEvent event;

  const AuditEntry({
    required this.timestamp,
    required this.event,
  });
}
