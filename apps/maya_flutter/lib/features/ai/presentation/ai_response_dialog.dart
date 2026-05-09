/// R8: AI Response Dialog
///
/// Shown when an AI command is triggered from the command palette or overlay.
/// Streams the response in real-time with copy/send-to-AI-page actions.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/ai_inline_service.dart';

class AiResponseDialog extends StatefulWidget {
  const AiResponseDialog({
    super.key,
    required this.title,
    required this.stream,
  });

  final String title;
  final Stream<String> stream;

  /// Convenience constructor — builds the stream from a payload string.
  static Future<void> show(
    BuildContext context, {
    required String title,
    required Stream<String> stream,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AiResponseDialog(title: title, stream: stream),
    );
  }

  @override
  State<AiResponseDialog> createState() => _AiResponseDialogState();
}

class _AiResponseDialogState extends State<AiResponseDialog> {
  final _buffer = StringBuffer();
  StreamSubscription<String>? _sub;
  bool _done = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.stream.listen(
      (chunk) {
        if (mounted) setState(() => _buffer.write(chunk));
      },
      onDone: () {
        if (mounted) setState(() => _done = true);
      },
      onError: (e) {
        if (mounted) {
          setState(() {
            _buffer.write('\n\nError: $e');
            _done = true;
            _error = true;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String get _text => _buffer.toString();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      actionsPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                Icon(Icons.auto_awesome_rounded, size: 16, color: cs.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (!_done)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: 600,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: _text.isEmpty && !_done
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              : SingleChildScrollView(
                  child: SelectableText(
                    _text.isEmpty ? '…' : _text,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: _error ? cs.error : null,
                    ),
                  ),
                ),
        ),
      ),
      actions: [
        if (_done && _text.isNotEmpty && !_error) ...[
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Copied to clipboard'),
                  duration: Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_done ? 'Close' : 'Cancel'),
        ),
      ],
    );
  }
}

/// Builds the correct [AiInlineService] stream from a command payload string.
/// Payload format: `<operation>:<content>` or `<operation>-clipboard`.
Stream<String> buildAiStream(String payload, {String? clipboardText}) {
  final ai = AiInlineService.instance;
  final parts = payload.split(':');
  final op = parts.first;
  final arg = parts.length > 1 ? parts.sublist(1).join(':') : '';

  switch (op) {
    case 'ask':
      return ai.ask(arg);
    case 'rewrite':
      return ai.rewrite(arg);
    case 'rewrite-clipboard':
      return ai.rewrite(clipboardText ?? '');
    case 'summarize':
      return ai.summarize(arg);
    case 'summarize-clipboard':
      return ai.summarize(clipboardText ?? '');
    case 'translate':
      // payload: translate:<text>:<targetLang>
      final textParts = payload.split(':');
      final text = textParts.length > 1 ? textParts[1] : '';
      final lang = textParts.length > 2 ? textParts[2] : 'en';
      return ai.translate(text, to: lang);
    case 'translate-clipboard':
      final lang = arg.isNotEmpty ? arg : 'en';
      return ai.translate(clipboardText ?? '', to: lang);
    default:
      // Tone rewrites: rewrite-formal, rewrite-casual, etc.
      if (op.startsWith('rewrite-')) {
        final tone = op.substring(8);
        return ai.rewrite(arg, tone: tone);
      }
      return ai.ask(payload);
  }
}

/// Human-readable title for a payload.
String aiPayloadTitle(String payload) {
  final parts = payload.split(':');
  final op = parts.first;
  final arg = parts.length > 1 ? parts.sublist(1).join(':') : '';
  final short = arg.length > 60 ? '${arg.substring(0, 60)}…' : arg;

  return switch (op) {
    'ask' => 'Ask AI: $short',
    'rewrite' => 'Rewrite',
    'rewrite-clipboard' => 'Rewrite clipboard',
    'summarize' => 'Summarize',
    'summarize-clipboard' => 'Summarize clipboard',
    'translate' => 'Translate → ${parts.length > 2 ? parts[2] : 'en'}',
    'translate-clipboard' =>
      'Translate clipboard → ${arg.isNotEmpty ? arg : 'en'}',
    _ when op.startsWith('rewrite-') =>
      '${op.substring(8)[0].toUpperCase()}${op.substring(9)} rewrite',
    _ => 'AI: $short',
  };
}
