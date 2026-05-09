/// Voice Dictation Service — Phase V1 + V2 + V3
///
/// Wraps speech_to_text with:
///   - 110+ language support via locale enumeration
///   - Smart punctuation post-processing
///   - Real-time partial transcript streaming
///   - Clipboard bridge (Phase V2): copy + auto-paste via Ctrl+V
///   - Rust typing injection (Phase V3): SendInput into active app
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/native/rust_bridge.dart';

// ── Language model ────────────────────────────────────────────────────────────

class VoiceLanguage {
  const VoiceLanguage({required this.name, required this.localeId});
  final String name;
  final String localeId;

  @override
  String toString() => name;
}

// ── Dictation state ───────────────────────────────────────────────────────────

enum DictationState { idle, initializing, ready, listening, processing, error }

class DictationResult {
  const DictationResult({
    required this.text,
    required this.isFinal,
    required this.confidence,
  });
  final String text;
  final bool isFinal;
  final double confidence;
}

// ── Service ───────────────────────────────────────────────────────────────────

class VoiceDictationService extends ChangeNotifier {
  VoiceDictationService();

  final SpeechToText _stt = SpeechToText();

  // State
  DictationState _state = DictationState.idle;
  DictationState get state => _state;
  bool get isListening => _state == DictationState.listening;
  bool get isReady => _state == DictationState.ready;

  // Transcript
  String _partialText = '';
  String get partialText => _partialText;
  final List<String> _segments = [];
  List<String> get segments => List.unmodifiable(_segments);
  String get fullTranscript => _segments.join(' ');

  // Audio level
  double _soundLevel = 0.0;
  double get soundLevel => _soundLevel;

  // Confidence
  double _confidence = 0.0;
  double get confidence => _confidence;

  // Error
  String _lastError = '';
  String get lastError => _lastError;

  // Languages
  List<VoiceLanguage> _languages = [];
  List<VoiceLanguage> get languages => _languages;
  VoiceLanguage? _selectedLanguage;
  VoiceLanguage? get selectedLanguage => _selectedLanguage;

  // Smart punctuation toggle
  bool smartPunctuation = true;

  // Streams
  final _resultController = StreamController<DictationResult>.broadcast();
  Stream<DictationResult> get onResult => _resultController.stream;

  // ── Lifecycle ───────────────────────────────────────────────────────────────

  Future<bool> initialize() async {
    _setState(DictationState.initializing);
    try {
      final ok = await _stt.initialize(
        onStatus: _onStatus,
        onError: _onError,
      );
      if (ok) {
        await _loadLanguages();
        _setState(DictationState.ready);
      } else {
        _setState(DictationState.error);
        _lastError = 'Speech recognition not available on this device.';
        notifyListeners();
      }
      return ok;
    } catch (e) {
      _lastError = e.toString();
      _setState(DictationState.error);
      return false;
    }
  }

  Future<void> _loadLanguages() async {
    try {
      final locales = await _stt.locales();
      _languages = locales
          .map((l) => VoiceLanguage(name: l.name, localeId: l.localeId))
          .toList();
      // Default to system locale or en_US
      _selectedLanguage = _languages.firstWhere(
        (l) => l.localeId.startsWith('en_US'),
        orElse: () => _languages.isNotEmpty
            ? _languages.first
            : const VoiceLanguage(name: 'English (US)', localeId: 'en_US'),
      );
    } catch (_) {
      _languages = [
        const VoiceLanguage(name: 'English (US)', localeId: 'en_US')
      ];
      _selectedLanguage = _languages.first;
    }
    notifyListeners();
  }

  void setLanguage(VoiceLanguage lang) {
    _selectedLanguage = lang;
    notifyListeners();
  }

  // ── Dictation control ───────────────────────────────────────────────────────

  Future<void> startListening() async {
    if (_state == DictationState.idle || _state == DictationState.error) {
      final ok = await initialize();
      if (!ok) return;
    }
    if (_state != DictationState.ready) return;

    _partialText = '';
    _lastError = '';
    _soundLevel = 0.0;
    _setState(DictationState.listening);

    await _stt.listen(
      onResult: _onResult,
      onSoundLevelChange: (level) {
        _soundLevel = level;
        notifyListeners();
      },
      localeId: _selectedLanguage?.localeId,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
      ),
    );
  }

  Future<void> stopListening() async {
    await _stt.stop();
    _soundLevel = 0.0;
    _setState(DictationState.ready);
  }

  Future<void> cancelListening() async {
    await _stt.cancel();
    _partialText = '';
    _soundLevel = 0.0;
    _setState(DictationState.ready);
  }

  void clearTranscript() {
    _segments.clear();
    _partialText = '';
    _confidence = 0.0;
    notifyListeners();
  }

  /// Force a UI refresh (e.g. after toggling smartPunctuation externally).
  void refresh() => notifyListeners();

  // ── Phase V2: Clipboard bridge ──────────────────────────────────────────────

  /// Copy transcript to clipboard, then simulate Ctrl+V to paste into active app.
  Future<bool> pasteToActiveApp(String text) async {
    if (text.isEmpty) return false;
    await Clipboard.setData(ClipboardData(text: text));

    // Phase V3: try Rust injection first (faster, no clipboard pollution)
    if (await typeViaRust(text)) return true;

    // Phase V2 fallback: simulate Ctrl+V
    try {
      await _simulatePaste();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _simulatePaste() async {
    // Small delay to ensure clipboard is set before paste
    await Future.delayed(const Duration(milliseconds: 80));
    // Use PowerShell to send Ctrl+V to the active window
    await Process.run(
      'powershell',
      [
        '-Command',
        r'Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.SendKeys]::SendWait("^v")'
      ],
      runInShell: false,
    );
  }

  // ── Phase V3: Rust typing injection ────────────────────────────────────────

  /// Inject text directly into the focused window via Win32 SendInput.
  /// Returns true if Rust bridge is available and injection succeeded.
  Future<bool> typeViaRust(String text) async {
    if (!RustBridge.isConfigured && !RustBridge.initialize()) return false;
    try {
      return RustBridge.typeText(text);
    } catch (_) {
      return false;
    }
  }

  /// Get the title of the currently focused window (for display).
  String getFocusedWindowTitle() {
    if (!RustBridge.isConfigured && !RustBridge.initialize()) return '';
    try {
      return RustBridge.getFocusedWindow();
    } catch (_) {
      return '';
    }
  }

  // ── Smart punctuation ───────────────────────────────────────────────────────

  /// Apply smart punctuation rules to raw STT output.
  /// Handles: sentence capitalisation, comma/period/question/exclamation
  /// voice commands, and basic sentence-end detection.
  static String applySmartPunctuation(String raw) {
    if (raw.trim().isEmpty) return raw;

    var text = raw.trim();

    // Voice punctuation commands → actual punctuation
    final commands = {
      RegExp(r'\bcomma\b', caseSensitive: false): ',',
      RegExp(r'\bfull stop\b', caseSensitive: false): '.',
      RegExp(r'\bperiod\b', caseSensitive: false): '.',
      RegExp(r'\bquestion mark\b', caseSensitive: false): '?',
      RegExp(r'\bexclamation mark\b', caseSensitive: false): '!',
      RegExp(r'\bexclamation point\b', caseSensitive: false): '!',
      RegExp(r'\bnew line\b', caseSensitive: false): '\n',
      RegExp(r'\bnew paragraph\b', caseSensitive: false): '\n\n',
      RegExp(r'\bopen bracket\b', caseSensitive: false): '(',
      RegExp(r'\bclose bracket\b', caseSensitive: false): ')',
      RegExp(r'\bopen quote\b', caseSensitive: false): '"',
      RegExp(r'\bclose quote\b', caseSensitive: false): '"',
      RegExp(r'\bdash\b', caseSensitive: false): '—',
      RegExp(r'\bcolon\b', caseSensitive: false): ':',
      RegExp(r'\bsemicolon\b', caseSensitive: false): ';',
    };

    for (final entry in commands.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }

    // Capitalise first letter
    if (text.isNotEmpty) {
      text = text[0].toUpperCase() + text.substring(1);
    }

    // Capitalise after sentence-ending punctuation
    text = text.replaceAllMapped(
      RegExp(r'([.!?]\s+)([a-z])'),
      (m) => '${m.group(1)}${m.group(2)!.toUpperCase()}',
    );

    // Add period at end if no punctuation and text is long enough
    final trimmed = text.trimRight();
    if (trimmed.length > 10 &&
        !trimmed.endsWith('.') &&
        !trimmed.endsWith('!') &&
        !trimmed.endsWith('?') &&
        !trimmed.endsWith(',') &&
        !trimmed.endsWith(':') &&
        !trimmed.endsWith('\n')) {
      text = '$trimmed.';
    }

    return text;
  }

  // ── Internal callbacks ──────────────────────────────────────────────────────

  void _onStatus(String status) {
    debugPrint('[Voice] status: $status');
    switch (status) {
      case 'listening':
        _setState(DictationState.listening);
      case 'notListening':
      case 'done':
        if (_state == DictationState.listening) {
          _setState(DictationState.ready);
        }
    }
  }

  void _onError(SpeechRecognitionError error) {
    debugPrint('[Voice] error: ${error.errorMsg}');
    _lastError = error.errorMsg;
    if (error.permanent) {
      _setState(DictationState.error);
    } else {
      _setState(DictationState.ready);
    }
  }

  void _onResult(SpeechRecognitionResult result) {
    var words = result.recognizedWords.trim();
    if (words.isEmpty) return;

    if (smartPunctuation) {
      words = applySmartPunctuation(words);
    }

    _partialText = words;
    if (result.hasConfidenceRating) {
      _confidence = result.confidence;
    }

    if (result.finalResult) {
      _segments.add(words);
      _partialText = '';
    }

    _resultController.add(DictationResult(
      text: words,
      isFinal: result.finalResult,
      confidence: _confidence,
    ));

    notifyListeners();
  }

  void _setState(DictationState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _stt.cancel();
    _resultController.close();
    super.dispose();
  }
}
