library keyboard_window;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maya_flutter/features/smart_keyboard/data/providers/providers.dart';
import 'package:maya_flutter/features/smart_keyboard/data/services/smart_keyboard_ffi_bridge.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/widgets/widgets.dart';

/// Standalone keyboard window - opens in a separate window
class KeyboardWindow extends ConsumerStatefulWidget {
  const KeyboardWindow({super.key});

  @override
  ConsumerState<KeyboardWindow> createState() => _KeyboardWindowState();
}

class _KeyboardWindowState extends ConsumerState<KeyboardWindow> {
  final SmartKeyboardFFIBridge _ffiBridge = SmartKeyboardFFIBridge();

  @override
  void initState() {
    super.initState();
    _initializeFFI();
  }

  Future<void> _initializeFFI() async {
    try {
      await _ffiBridge.initialize();
      debugPrint('FFI Bridge initialized for keyboard window');
    } catch (e) {
      debugPrint('FFI initialization error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLanguage = ref.watch(currentLanguageProvider);
    final recordingState = ref.watch(voiceRecordingStateProvider);

    return MaterialApp(
      title: 'Maya Smart Keyboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF120808),
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF120808),
        body: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // MicTab keyboard
              MicTabKeyboard(
                onTextInput: _handleTextInput,
                onVoiceToggle: _toggleVoiceInput,
                isListening: recordingState == VoiceRecordingState.recording,
                language: currentLanguage.displayName,
              ),
              const SizedBox(height: 16),
              // Active window display
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildActiveWindowDisplay(),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveWindowDisplay() {
    final activeWindow = ref.watch(activeWindowTitleProvider);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1A0A0A),
        border: Border.all(
          color: const Color(0xFF8B1A1A),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Active Window:',
            style: TextStyle(
              color: Color(0xFF999999),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          activeWindow.when(
            data: (title) => Text(
              title.isEmpty ? '(No active window)' : title,
              style: const TextStyle(
                color: Color(0xFFEEEEEE),
                fontSize: 13,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            loading: () => const Text(
              'Loading...',
              style: TextStyle(
                color: Color(0xFF666666),
                fontSize: 12,
              ),
            ),
            error: (error, stack) => Text(
              'Error: $error',
              style: const TextStyle(
                color: Color(0xFFE53935),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleTextInput(String text, {int delayMs = 50}) async {
    try {
      final success = await _sendKeyboardInput(text, delayMs: delayMs);
      if (!success) {
        debugPrint('Failed to inject text: $text');
      }
    } catch (e) {
      debugPrint('Error sending text: $e');
    }
  }

  void _toggleVoiceInput() {
    debugPrint('Voice toggle requested');
  }

  Future<bool> _sendKeyboardInput(String text, {int delayMs = 50}) async {
    if (text.isEmpty) return true;

    if (text.startsWith('\x00')) {
      return _sendShortcut(text.substring(1));
    }

    switch (text) {
      case '\b':
        return (await _ffiBridge.injectKey(0x08)) > 0;
      case '\n':
      case '\r':
        return (await _ffiBridge.injectKey(0x0D)) > 0;
      case '\t':
        return (await _ffiBridge.injectKey(0x09)) > 0;
      case '←':
        return (await _ffiBridge.injectKey(0x25)) > 0;
      case '↑':
        return (await _ffiBridge.injectKey(0x26)) > 0;
      case '→':
        return (await _ffiBridge.injectKey(0x27)) > 0;
      case '↓':
        return (await _ffiBridge.injectKey(0x28)) > 0;
      default:
        return (await _ffiBridge.sendTextToActiveWindow(text,
                delayMs: delayMs)) >
            0;
    }
  }

  Future<bool> _sendShortcut(String shortcut) async {
    final lower = shortcut.toLowerCase();
    if (!lower.startsWith('ctrl') || lower.length != 5) {
      return false;
    }

    final keyCode = _shortcutKeyCode(lower[4]);
    if (keyCode == null) {
      return false;
    }

    return (await _ffiBridge.sendCtrlShortcut(keyCode)) > 0;
  }

  int? _shortcutKeyCode(String key) {
    if (key.isEmpty) return null;
    final code = key.toUpperCase().codeUnitAt(0);
    if ((code >= 0x30 && code <= 0x39) || (code >= 0x41 && code <= 0x5A)) {
      return code;
    }
    return null;
  }
}
