/// NativeClipboardService — wires the Rust clipboard listener (R2) and
/// hotkey service (R5) into Flutter's reactive layer.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../native/rust_bridge.dart';

// ── Data model ────────────────────────────────────────────────────────────────

class ClipboardEntryNative {
  final int id;
  final String content;
  final String format;
  final DateTime timestamp;
  final String source;
  final int charCount;
  final bool isSensitive;
  final String category;

  const ClipboardEntryNative({
    required this.id,
    required this.content,
    required this.format,
    required this.timestamp,
    required this.source,
    required this.charCount,
    required this.isSensitive,
    required this.category,
  });

  factory ClipboardEntryNative.fromMap(Map<String, dynamic> m) {
    return ClipboardEntryNative(
      id: (m['id'] as num?)?.toInt() ?? 0,
      content: m['content'] as String? ?? '',
      format: m['type'] as String? ?? 'text',
      timestamp: m['timestamp_ms'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (m['timestamp_ms'] as num).toInt())
          : DateTime.now(),
      source: m['source'] as String? ?? 'system',
      charCount: (m['char_count'] as num?)?.toInt() ?? 0,
      isSensitive: m['is_sensitive'] as bool? ?? false,
      category: m['category'] as String? ?? 'Personal',
    );
  }
}

// ── NativeClipboardService ────────────────────────────────────────────────────

class NativeClipboardService {
  static final NativeClipboardService _instance =
      NativeClipboardService._internal();
  factory NativeClipboardService() => _instance;
  NativeClipboardService._internal();

  final _clipboardController =
      StreamController<ClipboardEntryNative>.broadcast();
  Stream<ClipboardEntryNative> get onClipboardChange =>
      _clipboardController.stream;

  final _hotkeyController = StreamController<String>.broadcast();
  Stream<String> get onHotkey => _hotkeyController.stream;

  Timer? _pollTimer;
  bool _isRunning = false;

  // Track last seen item id to emit only new entries
  int _lastSeenId = 0;

  void start({Duration pollInterval = const Duration(milliseconds: 500)}) {
    if (_isRunning) return;
    _isRunning = true;

    // Try to start the Rust native listener (R2 + R5)
    if (RustBridge.isConfigured || RustBridge.initialize()) {
      try {
        RustBridge.startListener();
        RustBridge.startHotkeyService();
      } catch (e) {
        debugPrint('RustBridge start error: $e');
      }
    }

    _pollTimer = Timer.periodic(pollInterval, (_) => _poll());
  }

  void stop() {
    _isRunning = false;
    _pollTimer?.cancel();
    _pollTimer = null;

    if (RustBridge.isConfigured) {
      try {
        RustBridge.stopListener();
        RustBridge.stopHotkeyService();
      } catch (_) {}
    }
  }

  Future<void> _poll() async {
    if (!_isRunning) return;

    // ── Clipboard events (R2) ──────────────────────────────────────────────
    if (RustBridge.isConfigured) {
      try {
        final items = RustBridge.getLatestItems(limit: 20);
        for (final m in items) {
          final id = (m['id'] as num?)?.toInt() ?? 0;
          if (id > _lastSeenId) {
            _lastSeenId = id;
            _clipboardController.add(ClipboardEntryNative.fromMap(m));
          }
        }
      } catch (e) {
        debugPrint('RustBridge poll error: $e');
      }

      // ── Hotkey events (R5) ───────────────────────────────────────────────
      try {
        String? action;
        while ((action = RustBridge.pollHotkey()) != null) {
          _hotkeyController.add(action!);
        }
      } catch (e) {
        debugPrint('RustBridge hotkey poll error: $e');
      }
    } else {
      // Fallback: use Flutter's Clipboard API
      await _pollFlutterClipboard();
    }
  }

  String? _lastFlutterContent;

  Future<void> _pollFlutterClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty || text == _lastFlutterContent) return;
      _lastFlutterContent = text;

      final meta = _detectMeta(text);
      final entry = ClipboardEntryNative(
        id: DateTime.now().millisecondsSinceEpoch,
        content: text,
        format: meta.$1,
        timestamp: DateTime.now(),
        source: 'system',
        charCount: text.length,
        isSensitive: meta.$3,
        category: meta.$2,
      );
      _clipboardController.add(entry);
    } catch (e) {
      debugPrint('Flutter clipboard poll error: $e');
    }
  }

  (String, String, bool) _detectMeta(String text) {
    final t = text.trim();
    String type = 'text';
    if (RegExp(r'^https?://|www\.', caseSensitive: false).hasMatch(t)) {
      type = 'url';
    } else if (RegExp(r'^[\w\-.+]+@[\w\-.]+\.[A-Za-z]{2,}$').hasMatch(t)) {
      type = 'email';
    } else if (RegExp(
            r'(class\s+\w+|function\s+\w+|=>|import\s+|const\s+|let\s+|fn\s+\w+)',
            caseSensitive: false)
        .hasMatch(t)) {
      type = 'code';
    }
    final category = switch (type) {
      'url' || 'email' => 'Work',
      'code' => 'Code',
      _ => 'Personal',
    };
    final sensitive =
        RegExp(r'(password|otp|cvv|secret|token)', caseSensitive: false)
            .hasMatch(t);
    return (type, category, sensitive);
  }

  /// Returns the most recent [limit] clipboard entries from the in-memory cache.
  List<ClipboardEntryNative> getRecentItems({int limit = 10}) {
    if (RustBridge.isConfigured) {
      try {
        final raw = RustBridge.getLatestItems(limit: limit);
        return raw.map(ClipboardEntryNative.fromMap).toList();
      } catch (_) {}
    }
    return const [];
  }

  void dispose() {
    stop();
    _clipboardController.close();
    _hotkeyController.close();
  }
}

// ── GlobalHotkeyService (thin wrapper) ───────────────────────────────────────

class GlobalHotkeyService {
  static final GlobalHotkeyService _instance = GlobalHotkeyService._internal();
  factory GlobalHotkeyService() => _instance;
  GlobalHotkeyService._internal();

  Stream<String> get onHotkey => NativeClipboardService().onHotkey;

  void start() => NativeClipboardService().start();
  void stop() => NativeClipboardService().stop();
  void dispose() {}
}

// ── ClipboardService (compatibility shim) ────────────────────────────────────

class ClipboardService {
  static final ClipboardService _instance = ClipboardService._internal();
  factory ClipboardService() => _instance;
  ClipboardService._internal();

  final NativeClipboardService _native = NativeClipboardService();

  Stream<ClipboardEntryNative> get onClipboardChange =>
      _native.onClipboardChange;

  void startMonitoring(
      {Duration pollInterval = const Duration(milliseconds: 500)}) {
    _native.start(pollInterval: pollInterval);
  }

  void stopMonitoring() => _native.stop();
  void dispose() => _native.dispose();
}
