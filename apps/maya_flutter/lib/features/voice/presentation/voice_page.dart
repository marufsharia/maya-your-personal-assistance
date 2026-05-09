import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ai/domain/ai_compose_request.dart';
import '../data/voice_dictation_service.dart';
import 'voice_dictation_overlay.dart';

class VoicePage extends StatefulWidget {
  const VoicePage({super.key, required this.onSendToAi});
  final ValueChanged<AiComposeRequest> onSendToAi;

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> {
  final _service = VoiceDictationService();
  final _transcriptController = TextEditingController();
  StreamSubscription<DictationResult>? _resultSub;

  @override
  void initState() {
    super.initState();
    _service.initialize();
    _resultSub = _service.onResult.listen(_onResult);
  }

  void _onResult(DictationResult result) {
    if (!mounted) return;
    _transcriptController.text =
        result.isFinal ? _service.fullTranscript : result.text;
    _transcriptController.selection = TextSelection.collapsed(
      offset: _transcriptController.text.length,
    );
  }

  @override
  void dispose() {
    _resultSub?.cancel();
    _service.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_service.isListening) {
      await _service.stopListening();
    } else {
      await _service.startListening();
    }
  }

  Future<void> _copyTranscript() async {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('Nothing to copy.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _notify('Copied to clipboard.');
  }

  Future<void> _pasteToApp() async {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('Nothing to paste.');
      return;
    }
    final ok = await _service.pasteToActiveApp(text);
    _notify(ok
        ? 'Injected into active app.'
        : 'Copied to clipboard — paste manually.');
  }

  void _sendToAi([AiOperation? op]) {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('No transcript to send.');
      return;
    }
    widget.onSendToAi(AiComposeRequest(
      text: text,
      operation: op ?? AiOperation.none,
    ));
    _notify(op != null ? 'Sent to AI.' : 'Sent to AI input.');
  }

  void _insertPunctuation(String p) {
    final ctrl = _transcriptController;
    final sel = ctrl.selection;
    final base = sel.isValid ? sel.baseOffset : ctrl.text.length;
    final newText =
        ctrl.text.substring(0, base) + p + ctrl.text.substring(base);
    ctrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: base + p.length),
    );
  }

  void _notify(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) => _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final listening = _service.isListening;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Status bar ──────────────────────────────────────────────────────
        _StatusBar(service: _service, cs: cs),
        const SizedBox(height: 12),

        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Left: dictation panel ─────────────────────────────────────
              Expanded(
                flex: 3,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('Dictation',
                                style: Theme.of(context).textTheme.titleMedium),
                            const Spacer(),
                            // Smart punctuation toggle
                            _ToggleChip(
                              label: 'Smart punctuation',
                              icon: Icons.auto_fix_high_rounded,
                              value: _service.smartPunctuation,
                              onChanged: (v) {
                                _service.smartPunctuation = v;
                                _service.refresh();
                              },
                              cs: cs,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Language selector
                        _LanguageSelector(service: _service, cs: cs),
                        const SizedBox(height: 12),

                        // Transcript field
                        Expanded(
                          child: TextField(
                            controller: _transcriptController,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            decoration: InputDecoration(
                              hintText: listening
                                  ? 'Listening…'
                                  : 'Press the mic button to start dictating.',
                              hintStyle: TextStyle(
                                  color: listening
                                      ? const Color(0xFF059669)
                                      : cs.onSurfaceVariant),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Sound level
                        if (listening) ...[
                          _SoundLevelBar(level: _service.soundLevel, cs: cs),
                          const SizedBox(height: 8),
                        ],

                        // Action buttons
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: _toggleListening,
                              icon: Icon(listening
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded),
                              label:
                                  Text(listening ? 'Stop' : 'Start Dictation'),
                              style: listening
                                  ? FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669))
                                  : null,
                            ),
                            OutlinedButton.icon(
                              onPressed: _copyTranscript,
                              icon: const Icon(Icons.copy_rounded),
                              label: const Text('Copy'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _pasteToApp,
                              icon: const Icon(Icons.keyboard_rounded),
                              label: const Text('Type in App'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _service.clearTranscript(),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Clear'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Confidence + error
                        Row(
                          children: [
                            Text(
                              'Confidence: ${(_service.confidence * 100).toStringAsFixed(1)}%',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (_service.lastError.isNotEmpty) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _service.lastError,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: cs.error),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // ── Right: history + punctuation + AI ────────────────────────
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    // Punctuation panel
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Punctuation',
                                style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 10),
                            PunctuationPanel(onInsert: _insertPunctuation),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // AI actions
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Send to AI',
                                style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: () => _sendToAi(),
                                  icon: const Icon(Icons.auto_awesome_rounded,
                                      size: 16),
                                  label: const Text('Send'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _sendToAi(AiOperation.rewrite),
                                  icon:
                                      const Icon(Icons.edit_rounded, size: 16),
                                  label: const Text('Rewrite'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _sendToAi(AiOperation.summarize),
                                  icon: const Icon(Icons.summarize_rounded,
                                      size: 16),
                                  label: const Text('Summarize'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Segment history
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('History',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall),
                                  const Spacer(),
                                  Text('${_service.segments.length} segments',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Expanded(
                                child: _service.segments.isEmpty
                                    ? Center(
                                        child: Text(
                                          'Dictated segments appear here.',
                                          style: TextStyle(
                                              color: cs.onSurfaceVariant),
                                        ),
                                      )
                                    : ListView.separated(
                                        itemCount: _service.segments.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 4),
                                        itemBuilder: (context, i) {
                                          final seg = _service.segments[
                                              _service.segments.length - 1 - i];
                                          return ListTile(
                                            dense: true,
                                            leading: const Icon(
                                                Icons.graphic_eq_rounded,
                                                size: 16),
                                            title: Text(seg,
                                                style: const TextStyle(
                                                    fontSize: 13)),
                                            onTap: () {
                                              _transcriptController.text = seg;
                                            },
                                          );
                                        },
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Sub-widgets ───────────────────────────────────────────────────────────────

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.service, required this.cs});
  final VoiceDictationService service;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final stateLabel = switch (service.state) {
      DictationState.idle => 'Idle',
      DictationState.initializing => 'Initializing…',
      DictationState.ready => 'Ready',
      DictationState.listening => 'Listening',
      DictationState.processing => 'Processing…',
      DictationState.error => 'Error',
    };
    final stateColor = switch (service.state) {
      DictationState.listening => const Color(0xFF059669),
      DictationState.error => cs.error,
      DictationState.ready => cs.primary,
      _ => cs.onSurfaceVariant,
    };

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: stateColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text('Status: $stateLabel',
            style: TextStyle(fontWeight: FontWeight.w600, color: stateColor)),
        const SizedBox(width: 16),
        Text('Ctrl+Shift+R → floating overlay',
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        const Spacer(),
        OutlinedButton.icon(
          onPressed: () => service.initialize(),
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Reconnect'),
        ),
      ],
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  const _LanguageSelector({required this.service, required this.cs});
  final VoiceDictationService service;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    if (service.languages.isEmpty) {
      return Text('Loading languages…',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12));
    }
    return DropdownButtonFormField<VoiceLanguage>(
      value: service.selectedLanguage,
      decoration: const InputDecoration(
        labelText: 'Language',
        isDense: true,
      ),
      items: service.languages
          .map((l) => DropdownMenuItem(
                value: l,
                child: Text(l.name, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: (l) {
        if (l != null) service.setLanguage(l);
      },
    );
  }
}

class _SoundLevelBar extends StatelessWidget {
  const _SoundLevelBar({required this.level, required this.cs});
  final double level;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final normalized = ((level + 40) / 40).clamp(0.0, 1.0);
    return Row(
      children: [
        Text('Mic', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: normalized,
              minHeight: 5,
              backgroundColor: cs.outlineVariant,
              valueColor: const AlwaysStoppedAnimation(Color(0xFF059669)),
            ),
          ),
        ),
      ],
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
    required this.cs,
  });
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: value
              ? cs.primary.withValues(alpha: 0.1)
              : cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color:
                value ? cs.primary.withValues(alpha: 0.3) : cs.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14, color: value ? cs.primary : cs.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: value ? cs.primary : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
