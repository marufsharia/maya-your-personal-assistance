/// FFI Bridge for Rust smart keyboard module
///
/// This service handles communication with the Rust native layer
/// for Windows API operations like input injection and window management.

import 'dart:ffi';
import 'package:ffi/ffi.dart';

import '../../../../core/native/rust_bridge.dart';

typedef SendInputNative = Uint32 Function(
  Pointer<Utf8> text,
  Uint32 delay,
);
typedef SendInputDart = int Function(
  Pointer<Utf8> text,
  int delay,
);

typedef GetActiveWindowTitleNative = Pointer<Utf8> Function();
typedef GetActiveWindowTitleDart = Pointer<Utf8> Function();

typedef SetKeyboardLayoutNative = Uint8 Function(Pointer<Utf8> layoutCode);
typedef SetKeyboardLayoutDart = int Function(Pointer<Utf8> layoutCode);

typedef InjectKeyNative = Uint32 Function(Uint32 keyCode, Uint32 flags);
typedef InjectKeyDart = int Function(int keyCode, int flags);

typedef SendCtrlShortcutNative = Uint32 Function(Uint32 keyCode);
typedef SendCtrlShortcutDart = int Function(int keyCode);

typedef GetActiveLanguageNative = Pointer<Utf8> Function();
typedef GetActiveLanguageDart = Pointer<Utf8> Function();

/// Smart Keyboard FFI Bridge
class SmartKeyboardFFIBridge {
  static final SmartKeyboardFFIBridge _instance =
      SmartKeyboardFFIBridge._internal();
  bool _initialized = false;

  factory SmartKeyboardFFIBridge() {
    return _instance;
  }

  SmartKeyboardFFIBridge._internal();

  /// Initialize the FFI bridge
  Future<void> initialize() async {
    if (_initialized) return;

    // Ensure RustBridge is initialized first
    RustBridge.initialize();

    _initialized = true;
  }

  /// Send text to active window (inject text)
  ///
  /// [text]: The text to inject
  /// [delayMs]: Delay between keystrokes in milliseconds
  Future<int> sendTextToActiveWindow(String text, {int delayMs = 50}) async {
    await _ensureInitialized();

    try {
      // Use RustBridge's library lookup
      final sendInput =
          RustBridge.library!.lookupFunction<SendInputNative, SendInputDart>(
        'smart_keyboard_send_input',
      );

      final textPtr = text.toNativeUtf8();
      final result = sendInput(textPtr, delayMs);
      calloc.free(textPtr);

      return result;
    } catch (e) {
      // Fallback: try the generic typeText bridge. Return number of
      // characters injected on success, or 0 on failure.
      try {
        final ok = RustBridge.typeText(text);
        return ok ? (text.isEmpty ? 0 : text.length) : 0;
      } catch (_) {
        return 0;
      }
    }
  }

  /// Get the title of the active window
  Future<String> getActiveWindowTitle() async {
    await _ensureInitialized();

    try {
      final getTitle = RustBridge.library!
          .lookupFunction<GetActiveWindowTitleNative, GetActiveWindowTitleDart>(
              'smart_keyboard_get_active_window_title');

      final titlePtr = getTitle();
      if (titlePtr == nullptr) {
        return RustBridge.getFocusedWindow();
      }
      final title = titlePtr.toDartString();
      calloc.free(titlePtr);
      return title;
    } catch (e) {
      return RustBridge.getFocusedWindow();
    }
  }

  /// Inject a single key press
  ///
  /// [keyCode]: Virtual key code
  /// [flags]: Key flags (e.g., KEYEVENTF_KEYUP)
  Future<int> injectKey(int keyCode, {int flags = 0}) async {
    await _ensureInitialized();

    try {
      final injectKey =
          RustBridge.library!.lookupFunction<InjectKeyNative, InjectKeyDart>(
        'smart_keyboard_inject_key',
      );

      return injectKey(keyCode, flags);
    } catch (e) {
      throw Exception('Failed to inject key: $e');
    }
  }

  /// Inject a Ctrl+key shortcut, such as Ctrl+A or Ctrl+V.
  Future<int> sendCtrlShortcut(int keyCode) async {
    await _ensureInitialized();

    try {
      final sendShortcut = RustBridge.library!
          .lookupFunction<SendCtrlShortcutNative, SendCtrlShortcutDart>(
        'smart_keyboard_send_ctrl_shortcut',
      );

      return sendShortcut(keyCode);
    } catch (e) {
      throw Exception('Failed to send shortcut: $e');
    }
  }

  /// Set keyboard layout for current window
  ///
  /// [layoutCode]: Language code (e.g., "en", "bn")
  Future<int> setKeyboardLayout(String layoutCode) async {
    await _ensureInitialized();

    try {
      final setLayout = RustBridge.library!
          .lookupFunction<SetKeyboardLayoutNative, SetKeyboardLayoutDart>(
              'smart_keyboard_set_layout');

      final codePtr = layoutCode.toNativeUtf8();
      final result = setLayout(codePtr);
      calloc.free(codePtr);

      return result;
    } catch (e) {
      throw Exception('Failed to set keyboard layout: $e');
    }
  }

  /// Get currently active keyboard language
  Future<String> getActiveLanguage() async {
    await _ensureInitialized();

    try {
      final getLanguage = RustBridge.library!
          .lookupFunction<GetActiveLanguageNative, GetActiveLanguageDart>(
              'smart_keyboard_get_active_language');

      final langPtr = getLanguage();
      final language = langPtr.toDartString();
      calloc.free(langPtr);

      return language;
    } catch (e) {
      throw Exception('Failed to get active language: $e');
    }
  }

  /// Ensure FFI bridge is initialized
  Future<void> _ensureInitialized() async {
    if (!RustBridge.isConfigured) {
      await initialize();
    }
  }

  /// Check if bridge is available and working
  bool isAvailable() => RustBridge.isConfigured;
}
