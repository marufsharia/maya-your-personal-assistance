/// Providers for smart keyboard state management using Riverpod

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/data/services/services.dart';

// ═══════════════════════════════════════════════════════════════════════════
// FFI Bridge Provider
// ═══════════════════════════════════════════════════════════════════════════

final ffiProvider = Provider<SmartKeyboardFFIBridge>((ref) {
  return SmartKeyboardFFIBridge();
});

// ═══════════════════════════════════════════════════════════════════════════
// Voice Service Provider
// ═══════════════════════════════════════════════════════════════════════════

final voiceServiceProvider = Provider<VoiceServiceClient>((ref) {
  return VoiceServiceClient();
});

final personalDictionaryServiceProvider =
    Provider<PersonalDictionaryService>((ref) {
  return PersonalDictionaryService();
});

final personalDictionaryProvider =
    StateNotifierProvider<PersonalDictionaryNotifier, List<String>>((ref) {
  return PersonalDictionaryNotifier(
      ref.read(personalDictionaryServiceProvider));
});

// ═══════════════════════════════════════════════════════════════════════════
// Settings State Provider
// ═══════════════════════════════════════════════════════════════════════════

final keyboardSettingsProvider =
    StateNotifierProvider<KeyboardSettingsNotifier, KeyboardSettings>((ref) {
  return KeyboardSettingsNotifier(
    KeyboardSettings.createDefault('default_user'),
  );
});

class KeyboardSettingsNotifier extends StateNotifier<KeyboardSettings> {
  KeyboardSettingsNotifier(KeyboardSettings initial) : super(initial);

  void updateTheme(KeyboardTheme theme) {
    state = state.copyWith(theme: theme);
  }

  void updateLayoutPreference(KeyboardLayoutPreference preference) {
    state = state.copyWith(layoutPreference: preference);
  }

  void updateAutoStart(bool value) {
    state = state.copyWith(autoStartOnBoot: value);
  }

  void updateHotkey(String hotkey) {
    state = state.copyWith(globalHotkey: hotkey);
  }

  void updateWindowPosition(double x, double y) {
    state = state.copyWith(positionX: x, positionY: y);
  }

  void updateWindowSize(double width, double height) {
    state = state.copyWith(windowWidth: width, windowHeight: height);
  }

  void updateVoiceInput(bool enabled) {
    state = state.copyWith(enableVoiceInput: enabled);
  }

  void updateAlwaysOnTop(bool enabled) {
    state = state.copyWith(alwaysOnTop: enabled);
  }
}

class PersonalDictionaryNotifier extends StateNotifier<List<String>> {
  PersonalDictionaryNotifier(this._service) : super(const []) {
    _load();
  }

  final PersonalDictionaryService _service;

  Future<void> _load() async {
    state = await _service.loadWords();
  }

  Future<void> addWord(String word) async {
    state = await _service.addWord(word);
  }

  Future<void> removeWord(String word) async {
    state = await _service.removeWord(word);
  }

  Future<void> clear() async {
    await _service.clear();
    state = const [];
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Voice Input State Provider
// ═══════════════════════════════════════════════════════════════════════════

final voiceRecordingStateProvider =
    StateProvider<VoiceRecordingState>((ref) => VoiceRecordingState.idle);

final voiceInputHistoryProvider = StateProvider<List<VoiceInput>>((ref) => []);

final currentVoiceInputProvider = StateProvider<VoiceInput?>((ref) => null);

// ═══════════════════════════════════════════════════════════════════════════
// Current Keyboard Layout Provider
// ═══════════════════════════════════════════════════════════════════════════

final currentKeyboardLayoutProvider =
    StateProvider<KeyboardLayout?>((ref) => null);

final supportedLanguagesProvider =
    StateProvider<List<SupportedLanguage>>((ref) {
  return [
    SupportedLanguage.english,
    SupportedLanguage.bangla,
    SupportedLanguage.banglish,
  ];
});

final currentLanguageProvider =
    StateProvider<SupportedLanguage>((ref) => SupportedLanguage.english);

// ═══════════════════════════════════════════════════════════════════════════
// Active Window Provider
// ═══════════════════════════════════════════════════════════════════════════

final activeWindowTitleProvider =
    FutureProvider.autoDispose<String>((ref) async {
  final ffi = ref.watch(ffiProvider);
  return ffi.getActiveWindowTitle();
});

// ═══════════════════════════════════════════════════════════════════════════
// FFI Bridge Initialization Provider
// ═══════════════════════════════════════════════════════════════════════════

final ffiInitializationProvider = FutureProvider<bool>((ref) async {
  final ffi = ref.watch(ffiProvider);
  await ffi.initialize();
  return true;
});
