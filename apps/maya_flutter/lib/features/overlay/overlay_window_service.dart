/// R6: Overlay Window Service
///
/// Manages the floating overlay lifecycle. Listens to R5 hotkey events
/// (show_maya → toggle) and exposes a ValueNotifier so any widget can
/// react to visibility changes.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/services/native_clipboard_service.dart';

class OverlayWindowService {
  OverlayWindowService._();
  static final OverlayWindowService instance = OverlayWindowService._();

  final ValueNotifier<bool> isVisible = ValueNotifier(false);

  StreamSubscription<String>? _hotkeySubscription;
  bool _started = false;

  /// Start listening for hotkey events. Call once from app startup.
  void start() {
    if (_started) return;
    _started = true;
    _hotkeySubscription = GlobalHotkeyService().onHotkey.listen(_onHotkeyEvent);
    GlobalHotkeyService().start();
  }

  void _onHotkeyEvent(String action) {
    switch (action) {
      case 'show_maya':
        toggle();
      case 'quick_paste':
        show();
    }
  }

  void show() => isVisible.value = true;
  void hide() => isVisible.value = false;
  void toggle() => isVisible.value = !isVisible.value;

  void dispose() {
    _hotkeySubscription?.cancel();
    isVisible.dispose();
  }
}
