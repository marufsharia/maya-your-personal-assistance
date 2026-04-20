import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../domain/ai_compose_request.dart';
import '../data/ai_repository.dart';
import '../domain/ai_history_entry.dart';

class AiPage extends StatefulWidget {
  const AiPage({
    super.key,
    this.inputController,
    this.composeRequestListenable,
  });

  final TextEditingController? inputController;
  final ValueListenable<AiComposeRequest?>? composeRequestListenable;

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final _repo = AiRepository();
  late final TextEditingController _inputController;
  late final bool _ownsInputController;
  final _sourceLangController = TextEditingController(text: 'auto');
  final _targetLangController = TextEditingController(text: 'en');

  String _output = '';
  String _tone = 'improve';
  bool _isLoading = false;
  bool _serviceHealthy = false;
  bool _streamingMode = true;
  List<AiHistoryEntry> _history = const [];
  AiComposeRequest? _lastHandledComposeRequest;

  @override
  void initState() {
    super.initState();
    if (widget.inputController != null) {
      _inputController = widget.inputController!;
      _ownsInputController = false;
    } else {
      _inputController = TextEditingController();
      _ownsInputController = true;
    }
    _bootstrap();
    widget.composeRequestListenable?.addListener(_consumeComposeRequest);
    _consumeComposeRequest();
  }

  @override
  void dispose() {
    widget.composeRequestListenable?.removeListener(_consumeComposeRequest);
    if (_ownsInputController) {
      _inputController.dispose();
    }
    _sourceLangController.dispose();
    _targetLangController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await Future.wait([_checkHealth(), _loadHistory()]);
  }

  Future<void> _consumeComposeRequest() async {
    final request = widget.composeRequestListenable?.value;
    if (request == null || identical(request, _lastHandledComposeRequest)) {
      return;
    }
    _lastHandledComposeRequest = request;

    if (!mounted) {
      return;
    }

    setState(() {
      _inputController.text = request.text;
      _inputController.selection = TextSelection.collapsed(
        offset: _inputController.text.length,
      );
    });

    if (!request.shouldAutoRun || _isLoading) {
      return;
    }

    switch (request.operation) {
      case AiOperation.none:
        return;
      case AiOperation.rewrite:
        await _runRewrite();
        return;
      case AiOperation.summarize:
        await _runSummarize();
        return;
      case AiOperation.translate:
        await _runTranslate();
        return;
    }
  }

  Future<void> _checkHealth() async {
    try {
      final ok = await _repo.checkHealth();
      if (!mounted) {
        return;
      }
      setState(() => _serviceHealthy = ok);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _serviceHealthy = false);
    }
  }

  Future<void> _loadHistory() async {
    final items = await _repo.listHistory();
    if (!mounted) {
      return;
    }
    setState(() => _history = items);
  }

  Future<void> _runRewrite() async {
    await _runOperation(
      operation: 'rewrite',
      streamingTask: () => _repo.streamRewrite(
        text: _inputController.text,
        tone: _tone,
      ),
      requestTask: () =>
          _repo.rewrite(text: _inputController.text, tone: _tone),
      emptyMessage: 'Enter text to rewrite first.',
      tone: _tone,
      sourceLanguage: 'auto',
      targetLanguage: 'en',
    );
  }

  Future<void> _runSummarize() async {
    await _runOperation(
      operation: 'summarize',
      streamingTask: () => _repo.streamSummarize(text: _inputController.text),
      requestTask: () => _repo.summarize(text: _inputController.text),
      emptyMessage: 'Enter text to summarize first.',
      tone: 'summary',
      sourceLanguage: 'auto',
      targetLanguage: 'en',
    );
  }

  Future<void> _runTranslate() async {
    final sourceLanguage = _sourceLangController.text.trim();
    final targetLanguage = _targetLangController.text.trim();
    await _runOperation(
      operation: 'translate',
      streamingTask: () => _repo.streamTranslate(
        text: _inputController.text,
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      ),
      requestTask: () => _repo.translate(
        text: _inputController.text,
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      ),
      emptyMessage: 'Enter text to translate first.',
      tone: 'translate',
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }

  Future<void> _runOperation({
    required String operation,
    required Stream<String> Function() streamingTask,
    required Future<String> Function() requestTask,
    required String emptyMessage,
    required String tone,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final inputText = _inputController.text.trim();
    if (inputText.isEmpty) {
      _notify(emptyMessage);
      return;
    }

    setState(() {
      _isLoading = true;
      _output = '';
    });

    try {
      String result;
      if (_streamingMode) {
        final buffer = StringBuffer();
        await for (final chunk in streamingTask()) {
          buffer.write(chunk);
          if (!mounted) {
            return;
          }
          setState(() => _output = buffer.toString());
        }
        result = buffer.toString();
        if (result.isEmpty) {
          result = await requestTask();
          if (!mounted) {
            return;
          }
          setState(() => _output = result);
        }
      } else {
        result = await requestTask();
        if (!mounted) {
          return;
        }
        setState(() => _output = result);
      }

      await _repo.recordHistory(
        operation: operation,
        inputText: inputText,
        outputText: result,
        tone: tone,
        sourceLanguage: sourceLanguage,
        targetLanguage: targetLanguage,
      );
      await _loadHistory();
      if (!mounted) {
        return;
      }
      setState(() => _serviceHealthy = true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _serviceHealthy = false);
      _notify('AI request failed: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _clearHistory() async {
    await _repo.clearHistory();
    await _loadHistory();
    if (!mounted) {
      return;
    }
    _notify('AI history cleared.');
  }

  void _loadHistoryIntoEditor(AiHistoryEntry entry) {
    setState(() {
      _inputController.text = entry.inputText;
      _output = entry.outputText;
      _tone = entry.tone == 'summary' ? 'improve' : entry.tone;
      _sourceLangController.text = entry.sourceLanguage;
      _targetLangController.text = entry.targetLanguage;
    });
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
                _serviceHealthy
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_off_rounded,
                size: 18,
              ),
              label: Text(
                _serviceHealthy ? 'AI Service Online' : 'AI Service Offline',
              ),
            ),
            const SizedBox(width: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Live streaming'),
                Switch(
                  value: _streamingMode,
                  onChanged: (value) => setState(() => _streamingMode = value),
                ),
              ],
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: _checkHealth,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Check Connection'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _clearHistory,
              icon: const Icon(Icons.delete_sweep_rounded),
              label: const Text('Clear History'),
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
                        Text('Input',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 10),
                        Expanded(
                          child: TextField(
                            controller: _inputController,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            decoration: const InputDecoration(
                              hintText:
                                  'Paste text and run rewrite, summarize, or translate.',
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            DropdownButton<String>(
                              value: _tone,
                              items: const [
                                DropdownMenuItem(
                                    value: 'improve', child: Text('Improve')),
                                DropdownMenuItem(
                                    value: 'formal', child: Text('Formal')),
                                DropdownMenuItem(
                                    value: 'casual', child: Text('Casual')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _tone = v);
                                }
                              },
                            ),
                            FilledButton(
                              onPressed: _isLoading ? null : _runRewrite,
                              child: const Text('Rewrite'),
                            ),
                            FilledButton.tonal(
                              onPressed: _isLoading ? null : _runSummarize,
                              child: const Text('Summarize'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _sourceLangController,
                                decoration: const InputDecoration(
                                    labelText: 'Source lang'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _targetLangController,
                                decoration: const InputDecoration(
                                    labelText: 'Target lang'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _isLoading ? null : _runTranslate,
                              child: const Text('Translate'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('Result',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const Spacer(),
                                  if (_isLoading)
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                        .withValues(alpha: 0.35),
                                  ),
                                  child: SelectableText(
                                    _output.isEmpty
                                        ? 'AI response will appear here.'
                                        : _output,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 220,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('History',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                  const Spacer(),
                                  Text('${_history.length} saved'),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: _history.isEmpty
                                    ? const Center(
                                        child: Text('No AI history yet.'),
                                      )
                                    : ListView.separated(
                                        itemCount: _history.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(height: 8),
                                        itemBuilder: (context, index) {
                                          final item = _history[index];
                                          return ListTile(
                                            dense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            leading: const Icon(
                                              Icons.history_rounded,
                                            ),
                                            title: Text(item.operation),
                                            subtitle: Text(
                                              item.outputText,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            trailing: Text(
                                              _formatHistoryDate(
                                                  item.createdAt),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                            onTap: () =>
                                                _loadHistoryIntoEditor(item),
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

  String _formatHistoryDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$month/$day $hour:$minute';
  }
}
