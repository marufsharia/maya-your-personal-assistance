/// R8: AI Inline Service
///
/// Lightweight singleton for quick AI queries from the overlay and
/// command palette — no full AiPage needed.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ai_api_client.dart';
import 'ai_history_store.dart';
import 'ai_runtime_settings_store.dart';

class AiInlineService {
  AiInlineService._();
  static final AiInlineService instance = AiInlineService._();

  final _client = AiApiClient();
  final _history = AiHistoryStore();
  final _settingsStore = AiRuntimeSettingsStore();

  bool _initialised = false;

  /// Load saved runtime settings into the client once.
  Future<void> ensureInitialised() async {
    if (_initialised) return;
    _initialised = true;
    try {
      final settings = await _settingsStore.load();
      _client.setBaseUrl(settings.baseUrl);
    } catch (_) {}
  }

  /// Stream an AI response for a free-form [prompt].
  /// Falls back to a single-shot request if streaming yields nothing.
  Stream<String> ask(String prompt) async* {
    await ensureInitialised();
    final buffer = StringBuffer();
    try {
      await for (final chunk in _client.streamRewrite(
        text: prompt,
        tone: 'improve',
      )) {
        buffer.write(chunk);
        yield chunk;
      }
    } catch (_) {
      // streaming failed — try non-streaming
    }

    if (buffer.isEmpty) {
      try {
        final result = await _client.rewrite(text: prompt, tone: 'improve');
        yield result;
        buffer.write(result);
      } catch (e) {
        yield 'AI service unavailable. Check settings in the AI tab.';
        return;
      }
    }

    // Persist to history silently
    try {
      await _history.save(
        operation: 'ask',
        inputText: prompt,
        outputText: buffer.toString(),
        provider: 'inline',
        tone: 'improve',
        sourceLanguage: 'auto',
        targetLanguage: 'en',
      );
    } catch (_) {}
  }

  /// Stream a rewrite with a specific [tone].
  Stream<String> rewrite(String text, {String tone = 'improve'}) async* {
    await ensureInitialised();
    final buffer = StringBuffer();
    try {
      await for (final chunk in _client.streamRewrite(text: text, tone: tone)) {
        buffer.write(chunk);
        yield chunk;
      }
    } catch (_) {}

    if (buffer.isEmpty) {
      try {
        final result = await _client.rewrite(text: text, tone: tone);
        yield result;
        buffer.write(result);
      } catch (e) {
        yield 'Rewrite failed: $e';
        return;
      }
    }

    try {
      await _history.save(
        operation: 'rewrite',
        inputText: text,
        outputText: buffer.toString(),
        provider: 'inline',
        tone: tone,
        sourceLanguage: 'auto',
        targetLanguage: 'en',
      );
    } catch (_) {}
  }

  /// Stream a summarization.
  Stream<String> summarize(String text) async* {
    await ensureInitialised();
    final buffer = StringBuffer();
    try {
      await for (final chunk in _client.streamSummarize(text: text)) {
        buffer.write(chunk);
        yield chunk;
      }
    } catch (_) {}

    if (buffer.isEmpty) {
      try {
        final result = await _client.summarize(text: text);
        yield result;
        buffer.write(result);
      } catch (e) {
        yield 'Summarize failed: $e';
        return;
      }
    }

    try {
      await _history.save(
        operation: 'summarize',
        inputText: text,
        outputText: buffer.toString(),
        provider: 'inline',
        tone: 'summary',
        sourceLanguage: 'auto',
        targetLanguage: 'en',
      );
    } catch (_) {}
  }

  /// Stream a translation.
  Stream<String> translate(String text,
      {String from = 'auto', String to = 'en'}) async* {
    await ensureInitialised();
    final buffer = StringBuffer();
    try {
      await for (final chunk in _client.streamTranslate(
        text: text,
        sourceLanguage: from,
        targetLanguage: to,
      )) {
        buffer.write(chunk);
        yield chunk;
      }
    } catch (_) {}

    if (buffer.isEmpty) {
      try {
        final result = await _client.translate(
          text: text,
          sourceLanguage: from,
          targetLanguage: to,
        );
        yield result;
        buffer.write(result);
      } catch (e) {
        yield 'Translation failed: $e';
        return;
      }
    }

    try {
      await _history.save(
        operation: 'translate',
        inputText: text,
        outputText: buffer.toString(),
        provider: 'inline',
        tone: 'translate',
        sourceLanguage: from,
        targetLanguage: to,
      );
    } catch (_) {}
  }

  /// Quick health check.
  Future<bool> isAvailable() async {
    await ensureInitialised();
    try {
      return await _client.checkHealth();
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  void resetForTesting() => _initialised = false;
}
