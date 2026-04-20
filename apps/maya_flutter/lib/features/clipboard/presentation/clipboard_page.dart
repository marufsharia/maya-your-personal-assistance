import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ai/data/ai_repository.dart';
import '../data/clipboard_local_store.dart';
import '../data/clipboard_repository.dart';
import '../domain/clipboard_entry.dart';

class ClipboardPage extends StatefulWidget {
  const ClipboardPage({super.key});

  @override
  State<ClipboardPage> createState() => _ClipboardPageState();
}

class _ClipboardPageState extends State<ClipboardPage> {
  final _repository = ClipboardRepository();
  final _aiRepository = AiRepository();
  final _searchController = TextEditingController();
  final _translateTargetController = TextEditingController(text: 'en');

  List<ClipboardEntry> _items = const [];
  ClipboardStats _stats = const ClipboardStats(
      total: 0, pinned: 0, favorites: 0, sensitive: 0, last24Hours: 0);

  bool _isLoading = true;
  bool _busy = false;
  bool _pinnedOnly = false;
  bool _favoritesOnly = false;
  bool _recentOnly = false;
  bool _multiSelect = false;
  bool _monitorEnabled = false;
  bool _privateMode = false;
  bool _hideSensitive = true;
  bool _timelineView = false;
  bool _autoTranslateOnCapture = false;
  bool _showFloatingWidget = true;
  ClipboardSortMode _sortMode = ClipboardSortMode.newest;
  String _category = 'All';

  Timer? _monitorTimer;
  String _lastObservedClipboard = '';
  final Set<int> _selectedIds = <int>{};

  static const List<String> _categories = <String>[
    'All',
    'Work',
    'Personal',
    'Code',
    'General',
  ];

  static const Map<String, String> _templates = <String, String>{
    'Email Signature': 'Best regards,\nMaruf Sharia\nMaya Team',
    'Office Address': 'Maya Labs, Dhaka, Bangladesh',
    'Follow-up Reply':
        'Thanks for the update. I will review and get back shortly.',
    'Daily Standup': 'Yesterday: ...\nToday: ...\nBlockers: ...',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _monitorTimer?.cancel();
    _searchController.dispose();
    _translateTargetController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loaded = await _repository.list(
      query: _searchController.text,
      pinnedOnly: _pinnedOnly,
      favoritesOnly: _favoritesOnly,
      recentOnly: _recentOnly,
      category: _category,
      sortMode: _sortMode,
    );
    final stats = await _repository.stats();
    if (!mounted) {
      return;
    }
    setState(() {
      _items = loaded;
      _stats = stats;
      _isLoading = false;
      _selectedIds.removeWhere((id) => _items.every((item) => item.id != id));
    });
  }

  Future<void> _captureCurrentClipboard() async {
    setState(() => _busy = true);
    final saved = await _repository.saveCurrentClipboardText();

    if (saved != null && _privateMode && saved.isSensitive) {
      await _repository.deleteById(saved.id);
    } else if (saved != null && _autoTranslateOnCapture) {
      await _autoTranslateAndStore(saved);
    }

    await _load();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);

    String message;
    if (saved == null) {
      message = 'No text found in system clipboard.';
    } else if (_privateMode && saved.isSensitive) {
      message = 'Sensitive content blocked by Private Mode.';
    } else {
      message = 'Clipboard item captured.';
    }

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _autoTranslateAndStore(ClipboardEntry sourceEntry) async {
    try {
      final target = _translateTargetController.text.trim().isEmpty
          ? 'en'
          : _translateTargetController.text.trim();
      final translated = await _aiRepository.translate(
        text: sourceEntry.content,
        sourceLanguage: 'auto',
        targetLanguage: target,
      );
      if (translated.trim().isNotEmpty) {
        await _repository.saveManualText(translated, source: 'translated');
      }
    } catch (_) {
      // Optional enhancement only; ignore backend/network failures.
    }
  }

  Future<void> _createManualEntry({String? seed}) async {
    final controller = TextEditingController(text: seed ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add clipboard entry'),
          content: TextField(
            controller: controller,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Paste or type text to store in clipboard history',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (!mounted || text == null || text.trim().isEmpty) {
      return;
    }

    final normalized = text.trim();
    if (_privateMode && _looksSensitive(normalized)) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Sensitive content blocked by Private Mode.')),
      );
      return;
    }

    setState(() => _busy = true);
    await _repository.saveManualText(normalized, source: 'manual');
    await _load();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
  }

  Future<void> _togglePin(ClipboardEntry entry) async {
    await _repository.setPinned(entry: entry, pinned: !entry.isPinned);
    await _load();
  }

  Future<void> _toggleFavorite(ClipboardEntry entry) async {
    await _repository.setFavorite(entry: entry, favorite: !entry.isFavorite);
    await _load();
  }

  Future<void> _copyEntry(ClipboardEntry entry) async {
    await _repository.copyToSystemClipboard(entry);
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied to system clipboard.')),
    );
  }

  Future<void> _quickReplaceAndCopy(ClipboardEntry entry) async {
    final controller = TextEditingController(text: entry.content);
    final replaced = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Quick Replace Before Paste'),
          content: TextField(
            controller: controller,
            maxLines: 8,
            decoration: const InputDecoration(hintText: 'Edit text and copy'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('Copy'),
            ),
          ],
        );
      },
    );

    if (replaced == null || replaced.trim().isEmpty) {
      return;
    }

    await _repository.copyRawTextToSystemClipboard(replaced.trim());
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Edited text copied.')),
    );
  }

  Future<void> _deleteEntry(ClipboardEntry entry) async {
    await _repository.deleteById(entry.id);
    await _load();
  }

  Future<void> _clearUnpinned() async {
    setState(() => _busy = true);
    await _repository.clearUnpinned();
    await _load();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
  }

  Future<void> _autoCleanOld() async {
    setState(() => _busy = true);
    await _repository.autoCleanOld(days: 30);
    await _load();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content:
              Text('Auto-clean removed old non-pinned/non-favorite entries.')),
    );
  }

  Future<void> _toggleMonitor() async {
    if (_monitorEnabled) {
      _monitorTimer?.cancel();
      setState(() => _monitorEnabled = false);
      return;
    }

    setState(() => _monitorEnabled = true);
    _monitorTimer?.cancel();
    _monitorTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_busy) {
        return;
      }
      final saved = await _repository.saveCurrentClipboardText();
      if (saved == null) {
        return;
      }
      if (_privateMode && saved.isSensitive) {
        await _repository.deleteById(saved.id);
        return;
      }
      if (saved.content == _lastObservedClipboard) {
        return;
      }
      _lastObservedClipboard = saved.content;
      if (_autoTranslateOnCapture) {
        await _autoTranslateAndStore(saved);
      }
      await _load();
    });
  }

  void _toggleSelectionMode() {
    setState(() {
      _multiSelect = !_multiSelect;
      if (!_multiSelect) {
        _selectedIds.clear();
      }
    });
  }

  void _toggleSelected(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _bulkPin(bool value) async {
    if (_selectedIds.isEmpty) {
      return;
    }
    await _repository.setPinnedMany(_selectedIds.toList(growable: false),
        pinned: value);
    await _load();
  }

  Future<void> _bulkFavorite(bool value) async {
    if (_selectedIds.isEmpty) {
      return;
    }
    await _repository.setFavoriteMany(_selectedIds.toList(growable: false),
        favorite: value);
    await _load();
  }

  Future<void> _bulkDelete() async {
    if (_selectedIds.isEmpty) {
      return;
    }
    await _repository.deleteMany(_selectedIds.toList(growable: false));
    await _load();
  }

  Future<void> _bulkCopyMerged() async {
    if (_selectedIds.isEmpty) {
      return;
    }
    final selected =
        _items.where((item) => _selectedIds.contains(item.id)).toList();
    final merged = selected.map((item) => item.content).join('\n\n');
    await _repository.copyRawTextToSystemClipboard(merged);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('${selected.length} entries copied as merged text.')),
    );
  }

  Future<void> _shareText(String text, {required String subject}) async {
    try {
      await Share.share(text, subject: subject);
    } catch (_) {
      await _repository.copyRawTextToSystemClipboard(text);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Sharing unavailable on this platform. Copied instead.')),
      );
    }
  }

  Future<void> _shareEntry(ClipboardEntry entry) {
    return _shareText(entry.content, subject: 'Maya clipboard entry');
  }

  Future<void> _bulkShareSelected() async {
    if (_selectedIds.isEmpty) {
      return;
    }
    final selected =
        _items.where((item) => _selectedIds.contains(item.id)).toList();
    final payload = selected
        .map((item) => '[${_formatDate(item.createdAt)}] ${item.content}')
        .join('\n\n');
    await _shareText(payload, subject: 'Maya clipboard export');
  }

  Future<void> _editEntry(ClipboardEntry entry) async {
    final contentController = TextEditingController(text: entry.content);
    final categoryController = TextEditingController(text: entry.category);
    final tagsController = TextEditingController(text: entry.tags.join(', '));

    final result = await showDialog<_EditResult>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit clipboard entry'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: contentController,
                  maxLines: 8,
                  decoration:
                      const InputDecoration(hintText: 'Update entry content'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tagsController,
                  decoration: const InputDecoration(
                    labelText: 'Tags (comma separated)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(
                  _EditResult(
                    content: contentController.text,
                    category: categoryController.text,
                    tags: tagsController.text,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (!mounted || result == null || result.content.trim().isEmpty) {
      return;
    }

    final tags = result.tags
        .split(',')
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList(growable: false);

    await _repository.editEntry(
      entry: entry,
      content: result.content,
      category:
          result.category.trim().isEmpty ? 'General' : result.category.trim(),
      tags: tags,
    );
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Clipboard entry updated.')),
    );
  }

  Future<void> _runAiRewrite(ClipboardEntry entry) async {
    const tones = <String>['improve', 'formal', 'casual'];
    var tone = 'improve';

    final pickedTone = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('AI Rewrite Tone'),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return DropdownButton<String>(
                value: tone,
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setDialogState(() => tone = value);
                },
                items: tones
                    .map((item) =>
                        DropdownMenuItem(value: item, child: Text(item)))
                    .toList(growable: false),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(tone),
              child: const Text('Run'),
            ),
          ],
        );
      },
    );

    if (pickedTone == null) {
      return;
    }

    await _runAiAndSave(
      operation: () =>
          _aiRepository.rewrite(text: entry.content, tone: pickedTone),
      source: 'ai_rewrite',
    );
  }

  Future<void> _runAiSummarize(ClipboardEntry entry) async {
    await _runAiAndSave(
      operation: () => _aiRepository.summarize(text: entry.content),
      source: 'ai_summary',
    );
  }

  Future<void> _runAiTranslate(ClipboardEntry entry) async {
    final target = _translateTargetController.text.trim().isEmpty
        ? 'en'
        : _translateTargetController.text.trim();
    await _runAiAndSave(
      operation: () => _aiRepository.translate(
        text: entry.content,
        sourceLanguage: 'auto',
        targetLanguage: target,
      ),
      source: 'ai_translate',
    );
  }

  Future<void> _runAiAndSave({
    required Future<String> Function() operation,
    required String source,
  }) async {
    setState(() => _busy = true);
    try {
      final output = await operation();
      if (output.trim().isNotEmpty) {
        await _repository.saveManualText(output, source: source);
      }
      await _load();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI output saved to clipboard history.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI request failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _contextAction(ClipboardEntry entry) async {
    if (entry.type == 'email') {
      final uri = Uri.parse('mailto:${entry.content.trim()}');
      await launchUrl(uri);
      return;
    }
    if (entry.type == 'link') {
      final raw = entry.content.trim();
      final url = raw.startsWith('http') ? raw : 'https://$raw';
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }

    final number = double.tryParse(entry.content.trim());
    if (number != null) {
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Quick Number Actions'),
            content: Text(
              'Value: $number\nSquare: ${number * number}\nHalf: ${number / 2}\nDouble: ${number * 2}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );
      return;
    }

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('No context action available for this entry.')),
    );
  }

  void _clearFilters() {
    setState(() {
      _pinnedOnly = false;
      _favoritesOnly = false;
      _recentOnly = false;
      _sortMode = ClipboardSortMode.newest;
      _category = 'All';
      _searchController.clear();
    });
    _load();
  }

  Future<void> _insertTemplate(String key) async {
    final content = _templates[key];
    if (content == null) {
      return;
    }
    await _repository.saveManualText(content, source: 'template');
    await _load();
  }

  bool _looksSensitive(String text) {
    final patterns = <RegExp>[
      RegExp(r'\b\d{4}\s?\d{4}\s?\d{4}\s?\d{4}\b'),
      RegExp(r'\b\d{6}\b'),
      RegExp(r'(password|otp|cvv|secret|token)', caseSensitive: false),
    ];
    return patterns.any((pattern) => pattern.hasMatch(text));
  }

  Future<void> _handleShortcutPaste(int position) async {
    final latest = await _repository.list(sortMode: ClipboardSortMode.newest);
    if (latest.length < position) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No clipboard item at slot $position.')),
      );
      return;
    }
    await _repository.copyToSystemClipboard(latest[position - 1]);
    await _load();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Shortcut copied slot $position.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selectedIds.length;

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.digit1, control: true):
            _ClipboardSlotIntent(1),
        SingleActivator(LogicalKeyboardKey.digit2, control: true):
            _ClipboardSlotIntent(2),
        SingleActivator(LogicalKeyboardKey.digit3, control: true):
            _ClipboardSlotIntent(3),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _ClipboardSlotIntent: CallbackAction<_ClipboardSlotIntent>(
            onInvoke: (intent) {
              _handleShortcutPaste(intent.position);
              return null;
            },
          ),
        },
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 360,
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => _load(),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search_rounded),
                          hintText: 'Smart search (e.g. last copied code)',
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _busy ? null : _captureCurrentClipboard,
                      icon: const Icon(Icons.content_paste_go_rounded),
                      label: const Text('Capture'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _createManualEntry,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('New'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _toggleMonitor,
                      icon: Icon(_monitorEnabled
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      label: Text(
                          _monitorEnabled ? 'Stop Monitor' : 'Live Monitor'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _autoCleanOld,
                      icon: const Icon(Icons.auto_delete_rounded),
                      label: const Text('Auto Clean'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _clearUnpinned,
                      icon: const Icon(Icons.cleaning_services_rounded),
                      label: const Text('Clear Unpinned'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _toggleSelectionMode,
                      icon: Icon(_multiSelect
                          ? Icons.checklist_rtl_rounded
                          : Icons.checklist_rounded),
                      label: Text(_multiSelect ? 'Selection On' : 'Select'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MetricCard(
                        label: 'Total',
                        value: _stats.total.toString(),
                        icon: Icons.inventory_2_rounded),
                    _MetricCard(
                        label: 'Pinned',
                        value: _stats.pinned.toString(),
                        icon: Icons.push_pin_rounded),
                    _MetricCard(
                        label: 'Favorites',
                        value: _stats.favorites.toString(),
                        icon: Icons.star_rounded),
                    _MetricCard(
                        label: 'Sensitive',
                        value: _stats.sensitive.toString(),
                        icon: Icons.privacy_tip_rounded),
                    _MetricCard(
                        label: 'Last 24h',
                        value: _stats.last24Hours.toString(),
                        icon: Icons.schedule_rounded),
                    _MetricCard(
                      label: 'Mode',
                      value: _monitorEnabled ? 'Monitoring' : 'Manual',
                      icon: _monitorEnabled
                          ? Icons.podcasts_rounded
                          : Icons.touch_app_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: const Text('Pinned only'),
                      selected: _pinnedOnly,
                      onSelected: (value) {
                        setState(() => _pinnedOnly = value);
                        _load();
                      },
                    ),
                    FilterChip(
                      label: const Text('Favorites only'),
                      selected: _favoritesOnly,
                      onSelected: (value) {
                        setState(() => _favoritesOnly = value);
                        _load();
                      },
                    ),
                    FilterChip(
                      label: const Text('Last 24 hours'),
                      selected: _recentOnly,
                      onSelected: (value) {
                        setState(() => _recentOnly = value);
                        _load();
                      },
                    ),
                    FilterChip(
                      label: const Text('Timeline view'),
                      selected: _timelineView,
                      onSelected: (value) =>
                          setState(() => _timelineView = value),
                    ),
                    FilterChip(
                      label: const Text('Private mode'),
                      selected: _privateMode,
                      onSelected: (value) =>
                          setState(() => _privateMode = value),
                    ),
                    FilterChip(
                      label: const Text('Hide sensitive'),
                      selected: _hideSensitive,
                      onSelected: (value) =>
                          setState(() => _hideSensitive = value),
                    ),
                    FilterChip(
                      label: const Text('Floating widget'),
                      selected: _showFloatingWidget,
                      onSelected: (value) =>
                          setState(() => _showFloatingWidget = value),
                    ),
                    FilterChip(
                      label: const Text('Auto translate capture'),
                      selected: _autoTranslateOnCapture,
                      onSelected: (value) =>
                          setState(() => _autoTranslateOnCapture = value),
                    ),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: _translateTargetController,
                        decoration: const InputDecoration(labelText: 'Lang'),
                      ),
                    ),
                    DropdownButton<String>(
                      value: _category,
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        setState(() => _category = value);
                        _load();
                      },
                      items: _categories
                          .map((item) =>
                              DropdownMenuItem(value: item, child: Text(item)))
                          .toList(growable: false),
                    ),
                    DropdownButton<ClipboardSortMode>(
                      value: _sortMode,
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        setState(() => _sortMode = value);
                        _load();
                      },
                      items: const [
                        DropdownMenuItem(
                            value: ClipboardSortMode.newest,
                            child: Text('Newest')),
                        DropdownMenuItem(
                            value: ClipboardSortMode.oldest,
                            child: Text('Oldest')),
                        DropdownMenuItem(
                            value: ClipboardSortMode.mostUsed,
                            child: Text('Most used')),
                      ],
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Templates',
                      onSelected: _insertTemplate,
                      itemBuilder: (context) => _templates.keys
                          .map((key) => PopupMenuItem<String>(
                              value: key, child: Text(key)))
                          .toList(growable: false),
                      child: const Chip(label: Text('Templates')),
                    ),
                    TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: const Text('Reset filters'),
                    ),
                    if (_multiSelect)
                      Text('$selectedCount selected',
                          style: Theme.of(context).textTheme.labelLarge),
                  ],
                ),
                if (_multiSelect && selectedCount > 0) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _bulkPin(true),
                        icon: const Icon(Icons.push_pin_rounded),
                        label: const Text('Pin selected'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _bulkPin(false),
                        icon: const Icon(Icons.push_pin_outlined),
                        label: const Text('Unpin selected'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _bulkFavorite(true),
                        icon: const Icon(Icons.star_rounded),
                        label: const Text('Favorite selected'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _bulkFavorite(false),
                        icon: const Icon(Icons.star_border_rounded),
                        label: const Text('Unfavorite selected'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _bulkCopyMerged,
                        icon: const Icon(Icons.copy_all_rounded),
                        label: const Text('Copy merged'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _bulkShareSelected,
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('Share selected'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _bulkDelete,
                        icon: const Icon(Icons.delete_sweep_rounded),
                        label: const Text('Delete selected'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _items.isEmpty
                          ? const Center(child: Text('No clipboard items yet.'))
                          : _timelineView
                              ? _buildTimelineList()
                              : _buildFlatList(),
                ),
              ],
            ),
            if (_showFloatingWidget && _items.isNotEmpty)
              Positioned(
                right: 8,
                top: 14,
                child: _FloatingClipboardPanel(
                  items: _items.take(3).toList(growable: false),
                  onCopy: _copyEntry,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlatList() {
    return ListView.separated(
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _buildEntryCard(_items[index]),
    );
  }

  Widget _buildTimelineList() {
    final groups = <String, List<ClipboardEntry>>{};
    for (final item in _items) {
      final local = item.createdAt.toLocal();
      final key =
          '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
      groups.putIfAbsent(key, () => <ClipboardEntry>[]).add(item);
    }

    final sortedKeys = groups.keys.toList(growable: false)
      ..sort((a, b) => b.compareTo(a));

    final widgets = <Widget>[];
    for (final key in sortedKeys) {
      widgets.add(Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
        child: Text(key, style: Theme.of(context).textTheme.titleMedium),
      ));
      widgets.addAll(groups[key]!.map(_buildEntryCard));
      widgets.add(const SizedBox(height: 8));
    }

    return ListView(children: widgets);
  }

  Widget _buildEntryCard(ClipboardEntry item) {
    final sensitiveHidden = _hideSensitive && item.isSensitive;
    final displayText =
        sensitiveHidden ? '•••••••••• (Sensitive hidden)' : item.shortPreview;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_multiSelect)
                  Checkbox(
                    value: _selectedIds.contains(item.id),
                    onChanged: (_) => _toggleSelected(item.id),
                  ),
                if (item.isPinned)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.push_pin_rounded, size: 16),
                  ),
                if (item.isFavorite)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.star_rounded, size: 16),
                  ),
                Expanded(
                  child: Text(
                    '${item.type} • ${item.category} • ${item.source}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(_formatDate(item.createdAt),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(displayText, maxLines: 4),
            const SizedBox(height: 6),
            Text(
              '${item.charCount} chars • copied ${item.copyCount}x${item.lastCopiedAt == null ? '' : ' • last ${_formatDate(item.lastCopiedAt!)}'}${item.tags.isEmpty ? '' : ' • tags: ${item.tags.join('/')}'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (item.type == 'link' && !sensitiveHidden)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Preview: ${_linkPreview(item.content)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _copyEntry(item),
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _quickReplaceAndCopy(item),
                  icon: const Icon(Icons.find_replace_rounded),
                  label: const Text('Quick Replace'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _createManualEntry(seed: item.content),
                  icon: const Icon(Icons.note_add_rounded),
                  label: const Text('Duplicate'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _editEntry(item),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _shareEntry(item),
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Share'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _togglePin(item),
                  icon: Icon(item.isPinned
                      ? Icons.push_pin_outlined
                      : Icons.push_pin_rounded),
                  label: Text(item.isPinned ? 'Unpin' : 'Pin'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _toggleFavorite(item),
                  icon: Icon(item.isFavorite
                      ? Icons.star_border_rounded
                      : Icons.star_rounded),
                  label: Text(item.isFavorite ? 'Unfavorite' : 'Favorite'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _runAiRewrite(item),
                  icon: const Icon(Icons.auto_fix_high_rounded),
                  label: const Text('AI Rewrite'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _runAiSummarize(item),
                  icon: const Icon(Icons.summarize_rounded),
                  label: const Text('Summarize'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _runAiTranslate(item),
                  icon: const Icon(Icons.translate_rounded),
                  label: const Text('Translate'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _contextAction(item),
                  icon: const Icon(Icons.auto_awesome_motion_rounded),
                  label: const Text('Context Action'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _deleteEntry(item),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$month/$day ${local.year} $hour:$minute';
  }

  String _linkPreview(String raw) {
    final normalized = raw.startsWith('http') ? raw : 'https://$raw';
    final uri = Uri.tryParse(normalized);
    if (uri == null) {
      return raw;
    }
    return '${uri.host}${uri.path.isEmpty ? '' : uri.path}';
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodySmall),
                Text(value, style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingClipboardPanel extends StatelessWidget {
  const _FloatingClipboardPanel({
    required this.items,
    required this.onCopy,
  });

  final List<ClipboardEntry> items;
  final Future<void> Function(ClipboardEntry entry) onCopy;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quick Clipboard',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            ...items.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () => onCopy(entry),
                  child: Row(
                    children: [
                      const Icon(Icons.bolt_rounded, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          entry.shortPreview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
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
    );
  }
}

class _ClipboardSlotIntent extends Intent {
  const _ClipboardSlotIntent(this.position);

  final int position;
}

class _EditResult {
  const _EditResult({
    required this.content,
    required this.category,
    required this.tags,
  });

  final String content;
  final String category;
  final String tags;
}
