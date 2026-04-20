import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_recognition_error.dart';

import '../../ai/domain/ai_compose_request.dart';
import '../data/voice_recognition_service.dart';

class VoicePage extends StatefulWidget {
  const VoicePage({super.key, required this.onSendToAi});

  final ValueChanged<AiComposeRequest> onSendToAi;

  @override
  State<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends State<VoicePage> {
  final _service = VoiceRecognitionService();
  final _localeController = TextEditingController(text: 'en_US');
  final _transcriptController = TextEditingController();
  final List<String> _segments = <String>[];

  bool _available = false;
  bool _listening = false;
  String _status = 'idle';
  String _lastError = '';
  double _confidence = 0.0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    _localeController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final available = await _service.initialize(
        onStatus: _onStatus,
        onError: _onError,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _available = available;
        _status = available ? 'ready' : 'unavailable';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _available = false;
        _lastError = '$error';
        _status = 'failed';
      });
    }
  }

  void _onStatus(String status) {
    if (!mounted) {
      return;
    }
    setState(() {
      _status = status;
      _listening = status == 'listening';
    });
  }

  void _onError(SpeechRecognitionError error) {
    if (!mounted) {
      return;
    }
    setState(() {
      _lastError = error.errorMsg;
      _status = 'error';
      _listening = false;
    });
  }

  Future<void> _toggleListening() async {
    if (!_available) {
      await _initialize();
      if (!_available) {
        _notify('Speech recognition is not available on this device.');
        return;
      }
    }

    if (_listening) {
      await _service.stop();
      return;
    }

    setState(() {
      _status = 'listening';
      _lastError = '';
      _confidence = 0.0;
    });

    await _service.startListening(
      localeId: _localeController.text.trim().isEmpty
          ? null
          : _localeController.text.trim(),
      onResult: _onResult,
    );
  }

  void _onResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords.trim();
    if (!mounted) {
      return;
    }

    setState(() {
      _confidence =
          result.hasConfidenceRating ? result.confidence : _confidence;
      _transcriptController.text = words;
      _transcriptController.selection = TextSelection.collapsed(
        offset: _transcriptController.text.length,
      );
      if (result.finalResult && words.isNotEmpty) {
        _segments.add(words);
      }
      _listening = _service.isListening;
    });
  }

  Future<void> _clearTranscript() async {
    setState(() {
      _segments.clear();
      _transcriptController.clear();
      _confidence = 0.0;
    });
  }

  Future<void> _copyTranscript() async {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('No transcript to copy.');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _notify('Transcript copied to clipboard.');
  }

  void _sendToAi() {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('No transcript to send.');
      return;
    }
    widget.onSendToAi(AiComposeRequest(text: text));
    _notify('Transcript sent to AI input.');
  }

  void _sendToAiAndRun(AiOperation operation) {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) {
      _notify('No transcript to send.');
      return;
    }
    widget.onSendToAi(AiComposeRequest(text: text, operation: operation));
    _notify('Transcript sent to AI and operation started.');
  }

  void _notify(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Chip(
              avatar: Icon(
                _available ? Icons.mic_rounded : Icons.mic_off_rounded,
                size: 18,
              ),
              label:
                  Text(_available ? 'Microphone Ready' : 'Microphone Offline'),
            ),
            const SizedBox(width: 10),
            Text('Status: $_status'),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: _initialize,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reconnect'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Dictation',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _localeController,
                          decoration: const InputDecoration(
                            labelText: 'Locale ID',
                            hintText: 'en_US',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          child: TextField(
                            controller: _transcriptController,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            decoration: const InputDecoration(
                              hintText: 'Speak to transcribe text here.',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: _toggleListening,
                              icon: Icon(_listening
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded),
                              label:
                                  Text(_listening ? 'Stop' : 'Start Dictation'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _copyTranscript,
                              icon: const Icon(Icons.copy_rounded),
                              label: const Text('Copy'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _clearTranscript,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Clear'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: _sendToAi,
                              icon: const Icon(Icons.auto_awesome_rounded),
                              label: const Text('Send to AI'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _sendToAiAndRun(AiOperation.rewrite),
                              icon: const Icon(Icons.edit_rounded),
                              label: const Text('Send + Rewrite'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _sendToAiAndRun(AiOperation.summarize),
                              icon: const Icon(Icons.summarize_rounded),
                              label: const Text('Send + Summarize'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Confidence: ${(_confidence * 100).toStringAsFixed(1)}%',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (_lastError.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            _lastError,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                    color: Theme.of(context).colorScheme.error),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('History',
                                style: Theme.of(context).textTheme.titleMedium),
                            const Spacer(),
                            Text('${_segments.length} segments'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: _segments.isEmpty
                              ? const Center(
                                  child: Text(
                                      'Dictated segments will appear here.'),
                                )
                              : ListView.separated(
                                  itemCount: _segments.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final segment = _segments[index];
                                    return ListTile(
                                      leading:
                                          const Icon(Icons.graphic_eq_rounded),
                                      title: Text(segment),
                                      onTap: () {
                                        _transcriptController.text = segment;
                                        _transcriptController.selection =
                                            TextSelection.collapsed(
                                          offset: segment.length,
                                        );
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
    );
  }
}
