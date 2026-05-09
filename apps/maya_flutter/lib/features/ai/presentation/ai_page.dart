import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../domain/ai_compose_request.dart';
import '../data/ai_repository.dart';
import '../domain/ai_history_entry.dart';
import '../domain/ai_runtime_settings.dart';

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
  final _baseUrlController = TextEditingController();
  final _providerController = TextEditingController();
  final _modelController = TextEditingController();
  final _geminiApiKeyController = TextEditingController();

  String _output = '';
  String _tone = 'improve';
  bool _isLoading = false;
  bool _serviceHealthy = false;
  bool _streamingMode = true;
  bool _savingSettings = false;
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
    _baseUrlController.dispose();
    _providerController.dispose();
    _modelController.dispose();
    _geminiApiKeyController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await Future.wait([_loadRuntimeSettings(), _checkHealth(), _loadHistory()]);
  }

  Future<void> _loadRuntimeSettings() async {
    final settings = await _repo.loadRuntimeSettings();
    if (!mounted) {
      return;
    }
    setState(() {
      _baseUrlController.text = settings.baseUrl;
      _providerController.text = settings.provider;
      _modelController.text = settings.model;
      _geminiApiKeyController.text = settings.geminiApiKey;
    });
  }

  Future<void> _saveRuntimeSettings() async {
    final settings = AiRuntimeSettings(
      baseUrl: _baseUrlController.text.trim(),
      provider: _providerController.text.trim().isEmpty
          ? 'gemini'
          : _providerController.text.trim(),
      model: _modelController.text.trim().isEmpty
          ? 'gemini-1.5-flash'
          : _modelController.text.trim(),
      geminiApiKey: _geminiApiKeyController.text,
    );

    setState(() => _savingSettings = true);
    try {
      await _repo.saveRuntimeSettings(settings);
      await _checkHealth();
      if (!mounted) {
        return;
      }
      _notify('AI runtime settings saved.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _notify('Failed to save settings: $error');
    } finally {
      if (mounted) {
        setState(() => _savingSettings = false);
      }
    }
  }

  Future<void> _openSettingsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('AI Runtime Settings'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _baseUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Base URL',
                      hintText: 'http://127.0.0.1:8000',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _providerController,
                    decoration: const InputDecoration(
                      labelText: 'Provider',
                      hintText: 'gemini | mock | mymemory',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _modelController,
                    decoration: const InputDecoration(
                      labelText: 'Model',
                      hintText: 'gemini-1.5-flash',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _geminiApiKeyController,
                    decoration: const InputDecoration(
                      labelText: 'Gemini API Key (optional)',
                    ),
                    obscureText: true,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: _savingSettings
                  ? null
                  : () async {
                      await _saveRuntimeSettings();
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
              icon: const Icon(Icons.save_rounded),
              label: Text(_savingSettings ? 'Saving...' : 'Save'),
            ),
          ],
        );
      },
    );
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
      debugPrint('AI request failed: $error');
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
              onPressed: _savingSettings ? null : _openSettingsDialog,
              icon: const Icon(Icons.tune_rounded),
              label: const Text('AI Settings'),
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 960;
              final children = [
                // Input Section
                isWide
                    ? Expanded(
                        flex: 1,
                        child: _buildInputCard(context, isWide),
                      )
                    : _buildInputCard(context, isWide),

                SizedBox(width: isWide ? 12 : 0, height: isWide ? 0 : 12),

                // Result & History Section
                isWide
                    ? Expanded(
                        flex: 1,
                        child: _buildResultAndHistory(context, isWide),
                      )
                    : _buildResultAndHistory(context, isWide),
              ];

              return isWide
                  ? Row(children: children)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(children: children),
                    );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInputCard(BuildContext context, bool isWide) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: isWide ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Text('Input', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            isWide
                ? Expanded(child: _buildInputField())
                : SizedBox(height: 320, child: _buildInputField()),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: _tone,
                  items: const [
                    DropdownMenuItem(value: 'improve', child: Text('Improve')),
                    DropdownMenuItem(value: 'formal', child: Text('Formal')),
                    DropdownMenuItem(value: 'casual', child: Text('Casual')),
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
                    decoration: const InputDecoration(labelText: 'Source lang'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _targetLangController,
                    decoration: const InputDecoration(labelText: 'Target lang'),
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
    );
  }

  Widget _buildInputField() {
    return TextField(
      controller: _inputController,
      maxLines: null,
      expands: true,
      textAlignVertical: TextAlignVertical.top,
      decoration: const InputDecoration(
        hintText: 'Paste text and run rewrite, summarize, or translate.',
      ),
    );
  }

  Widget _buildResultAndHistory(BuildContext context, bool isWide) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Result Card
        isWide
            ? Expanded(child: _buildResultCard(context))
            : SizedBox(height: 400, child: _buildResultCard(context)),
        const SizedBox(height: 12),
        // History Card
        SizedBox(
          height: 220,
          child: _buildHistoryCard(context),
        ),
      ],
    );
  }

  Widget _buildResultCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Result', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                if (_isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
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
                  _output.isEmpty ? 'AI response will appear here.' : _output,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('History', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text('${_history.length} saved'),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _history.isEmpty
                  ? const Center(child: Text('No AI history yet.'))
                  : ListView.separated(
                      itemCount: _history.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _history[index];
                        return ListTile(
                          dense: true,
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 8),
                          leading: const Icon(Icons.history_rounded),
                          title: Text(item.operation),
                          subtitle: Text(
                            item.outputText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            _formatHistoryDate(item.createdAt),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onTap: () => _loadHistoryIntoEditor(item),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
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
