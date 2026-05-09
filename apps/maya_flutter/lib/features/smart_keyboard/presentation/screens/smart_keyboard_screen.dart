library smart_keyboard_screen;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maya_flutter/core/services/audio_recording_service.dart';
import 'package:maya_flutter/core/native/rust_bridge.dart';
import 'package:maya_flutter/features/smart_keyboard/data/providers/providers.dart';
import 'package:maya_flutter/features/smart_keyboard/data/services/smart_keyboard_ffi_bridge.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/widgets/widgets.dart';

/// Main keyboard screen
class SmartKeyboardScreen extends ConsumerStatefulWidget {
  const SmartKeyboardScreen({super.key});

  @override
  ConsumerState<SmartKeyboardScreen> createState() =>
      _SmartKeyboardScreenState();
}

class _SmartKeyboardScreenState extends ConsumerState<SmartKeyboardScreen> {
  final AudioRecordingService _recordingService = AudioRecordingService();
  final SmartKeyboardFFIBridge _ffiBridge = SmartKeyboardFFIBridge();

  @override
  void initState() {
    super.initState();
    _initializeFFI();
  }

  @override
  void dispose() {
    _recordingService.dispose();
    super.dispose();
  }

  Future<void> _initializeFFI() async {
    try {
      await _ffiBridge.initialize();
      debugPrint('FFI Bridge initialized successfully');
    } catch (e) {
      debugPrint('FFI initialization error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('FFI initialization failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(keyboardSettingsProvider);
    final currentLanguage = ref.watch(currentLanguageProvider);
    final recordingState = ref.watch(voiceRecordingStateProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF120808),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D0505),
        elevation: 0,
        title: const Text(
          'Smart Keyboard',
          style: TextStyle(color: Color(0xFFEEEEEE), fontSize: 16),
        ),
        actions: [
          Tooltip(
            message: 'Open in separate window',
            child: IconButton(
              icon: const Icon(Icons.open_in_new_rounded,
                  color: Color(0xFF00BFA5)),
              onPressed: _openSeparateWindow,
            ),
          ),
        ],
      ),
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
              child: _buildActiveWindowDisplay(settings),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveWindowDisplay(KeyboardSettings settings) {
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
      if (!success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to inject keyboard input')),
        );
      }
    } catch (e) {
      debugPrint('Error sending text: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _toggleVoiceInput() {
    // Placeholder for voice toggle
    debugPrint('Voice toggle requested');
  }

  Future<void> _openSeparateWindow() async {
    try {
      final code = RustBridge.createRustWindow();

      if (!mounted) return;

      if (code == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Rust keyboard window opened'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to open Rust window (code: $code)'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening window: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      debugPrint('Error launching separate window: $e');
    }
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
