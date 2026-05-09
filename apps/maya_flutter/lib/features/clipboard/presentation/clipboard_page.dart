import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ai/data/ai_repository.dart';
import '../data/clipboard_local_store.dart';
import '../data/clipboard_repository.dart';
import '../domain/clipboard_entry.dart';

enum ClipboardViewMode {
  list,
  grid,
  masonry,
}

class ClipboardPage extends StatefulWidget {
  const ClipboardPage({super.key});

  @override
  State<ClipboardPage> createState() => _ClipboardPageState();
}

class _ClipboardPageState extends State<ClipboardPage> {
  final _repository = ClipboardRepository();
  final _aiRepository = AiRepository();
  final _searchController = TextEditingController();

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
  bool _autoTranslateOnCapture = false;
  bool _showFloatingWidget = true;
  ClipboardSortMode _sortMode = ClipboardSortMode.newest;
  ClipboardViewMode _viewMode = ClipboardViewMode.list;
  String _category = 'All';
  String _translateTargetLanguage = 'en';

  Timer? _monitorTimer;
  String _lastObservedClipboard = '';
  final Set<int> _selectedIds = <int>{};
  final Map<String, String?> _linkPreviewCache = <String, String?>{};

  bool get _allVisibleSelected =>
      _items.isNotEmpty &&
      _items.every((item) => _selectedIds.contains(item.id));

  static const List<String> _categories = <String>[
    'All',
    'Work',
    'Personal',
    'Code',
    'General',
  ];

  static const Map<String, String> _translationLanguages = <String, String>{
    'en': 'English',
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'it': 'Italian',
    'pt': 'Portuguese',
    'ar': 'Arabic',
    'bn': 'Bengali',
    'hi': 'Hindi',
    'ja': 'Japanese',
  };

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

  Future<void> _importImage() async {
    const typeGroup = XTypeGroup(
      label: 'images',
      extensions: ['png', 'jpg', 'jpeg', 'bmp', 'gif', 'webp'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) {
      return;
    }

    setState(() => _busy = true);
    try {
      await _repository.saveImageFile(file.path, source: 'image');
      await _load();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image imported into clipboard history.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to import image: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _importImageAndExtractText() async {
    const typeGroup = XTypeGroup(
      label: 'images',
      extensions: ['png', 'jpg', 'jpeg', 'bmp', 'gif', 'webp'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) {
      return;
    }

    setState(() => _busy = true);
    try {
      await _repository.saveImageFile(file.path, source: 'screenshot');
      final extracted = await _extractTextFromImageFile(file.path);
      if (!mounted) {
        return;
      }
      if (extracted.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Image imported, but no text was detected.')),
        );
      } else {
        await _repository.saveManualText(extracted, source: 'ocr');
        await _load();
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Screenshot text extracted and saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OCR failed: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<String> _extractTextFromImageFile(String filePath) async {
    final uri = Uri.parse('https://api.ocr.space/parse/image');
    final request = http.MultipartRequest('POST', uri)
      ..fields['apikey'] = 'helloworld'
      ..fields['language'] = 'eng'
      ..fields['isOverlayRequired'] = 'false'
      ..files.add(await http.MultipartFile.fromPath('file', filePath));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw Exception('OCR request failed with status ${response.statusCode}.');
    }

    final result = jsonDecode(response.body) as Map<String, dynamic>;
    final parsed = result['ParsedResults'] as List<dynamic>?;
    if (parsed == null || parsed.isEmpty) {
      return '';
    }

    return (parsed.first['ParsedText'] as String?)?.trim() ?? '';
  }

  Future<void> _openImage(ClipboardEntry entry) async {
    if (entry.imagePath == null) {
      return;
    }
    final fileUri = Uri.file(entry.imagePath!);
    if (await canLaunchUrl(fileUri)) {
      await launchUrl(fileUri, mode: LaunchMode.externalApplication);
    }
  }

  String _normalizeUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  Future<String?> _fetchLinkTitle(String rawUrl) async {
    final normalized = _normalizeUrl(rawUrl);
    if (_linkPreviewCache.containsKey(normalized)) {
      return _linkPreviewCache[normalized];
    }

    try {
      final response = await http
          .get(Uri.parse(normalized))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        _linkPreviewCache[normalized] = null;
        return null;
      }
      final html = response.body;
      final match =
          RegExp(r'<title>(.*?)<\/title>', caseSensitive: false, dotAll: true)
              .firstMatch(html);
      final title = match?.group(1)?.trim();
      _linkPreviewCache[normalized] = title;
      return title;
    } catch (_) {
      _linkPreviewCache[normalized] = null;
      return null;
    }
  }

  Future<void> _autoTranslateAndStore(ClipboardEntry sourceEntry) async {
    try {
      final translated = await _aiRepository.translate(
        text: sourceEntry.content,
        sourceLanguage: 'auto',
        targetLanguage: _translateTargetLanguage,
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
    final shouldDelete = await _confirmAction(
      title: 'Delete entry?',
      message: 'This clipboard item will be removed permanently.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!shouldDelete) {
      return;
    }
    await _repository.deleteById(entry.id);
    await _load();
  }

  Future<void> _clearUnpinned() async {
    final shouldClear = await _confirmAction(
      title: 'Clear unpinned items?',
      message:
          'All unpinned clipboard entries will be deleted. Pinned entries remain safe.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!shouldClear) {
      return;
    }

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

    final shouldDelete = await _confirmAction(
      title: 'Delete selected entries?',
      message:
          '${_selectedIds.length} selected items will be removed permanently.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!shouldDelete) {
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
    await _runAiAndSave(
      operation: () => _aiRepository.translate(
        text: entry.content,
        sourceLanguage: 'auto',
        targetLanguage: _translateTargetLanguage,
      ),
      source: 'ai_translate',
    );
  }

  String get _filterStateKey =>
      '${_pinnedOnly ? 1 : 0}${_favoritesOnly ? 1 : 0}${_recentOnly ? 1 : 0}${_privateMode ? 1 : 0}${_hideSensitive ? 1 : 0}${_showFloatingWidget ? 1 : 0}${_autoTranslateOnCapture ? 1 : 0}|${_sortMode.name}|${_viewMode.name}|$_category|${_searchController.text}|$_translateTargetLanguage';

  String get _listStateKey =>
      '$_filterStateKey|${_items.map((item) => item.id).join(',')}';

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
    if (entry.type == 'image' && entry.imagePath != null) {
      await _openImage(entry);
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

  void _toggleSelectAllVisible() {
    if (_items.isEmpty) {
      return;
    }
    setState(() {
      if (_allVisibleSelected) {
        for (final item in _items) {
          _selectedIds.remove(item.id);
        }
      } else {
        for (final item in _items) {
          _selectedIds.add(item.id);
        }
      }
    });
  }

  Future<void> _handleEntryMenuAction(
      ClipboardEntry item, String action) async {
    switch (action) {
      case 'quick_replace':
        await _quickReplaceAndCopy(item);
        return;
      case 'duplicate':
        await _createManualEntry(seed: item.content);
        return;
      case 'edit':
        await _editEntry(item);
        return;
      case 'share':
        await _shareEntry(item);
        return;
      case 'ai_rewrite':
        await _runAiRewrite(item);
        return;
      case 'ai_summarize':
        await _runAiSummarize(item);
        return;
      case 'ai_translate':
        await _runAiTranslate(item);
        return;
      case 'context':
        await _contextAction(item);
        return;
      case 'delete':
        await _deleteEntry(item);
        return;
      default:
        return;
    }
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    )
                  : null,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selectedIds.length;
    final colorScheme = Theme.of(context).colorScheme;
    final compactLayout = MediaQuery.of(context).size.width < 960;
    final hasSearch = _searchController.text.trim().isNotEmpty;
    final activeFilterCount = <bool>[
      hasSearch,
      _pinnedOnly,
      _favoritesOnly,
      _recentOnly,
      _privateMode,
      _hideSensitive,
      _category != 'All',
      _sortMode != ClipboardSortMode.newest,
      _autoTranslateOnCapture,
    ].where((value) => value).length;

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
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colorScheme.surface,
                    colorScheme.surfaceContainerLowest,
                  ],
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: colorScheme.surfaceContainerHigh
                            .withValues(alpha: 0.65),
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Maya Clipboard',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall),
                              const SizedBox(height: 4),
                              Text(
                                'Capture text, images, and links with OCR, previews, and one-tap reuse.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              const Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(Icons.image_rounded, size: 16),
                                    label: Text('Image history'),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(Icons.document_scanner_rounded,
                                        size: 16),
                                    label: Text('OCR capture'),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(Icons.link_rounded, size: 16),
                                    label: Text('Link preview'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: _busy ? null : _captureCurrentClipboard,
                            icon: const Icon(Icons.content_paste_go_rounded),
                            label: const Text('Capture Now'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _createManualEntry,
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('New Entry'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _importImage,
                            icon: const Icon(Icons.image_rounded),
                            label: const Text('Import Image'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                _busy ? null : _importImageAndExtractText,
                            icon: const Icon(Icons.text_snippet_rounded),
                            label: const Text('OCR Image'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _toggleMonitor,
                            icon: Icon(_monitorEnabled
                                ? Icons.pause_circle_rounded
                                : Icons.play_circle_rounded),
                            label: Text(_monitorEnabled
                                ? 'Stop Monitor'
                                : 'Start Monitor'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _toggleSelectionMode,
                            icon: Icon(_multiSelect
                                ? Icons.checklist_rtl_rounded
                                : Icons.checklist_rounded),
                            label: Text(
                                _multiSelect ? 'Selection On' : 'Selection'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _MetricCard(
                              label: 'Total',
                              value: _stats.total.toString(),
                              icon: Icons.inventory_2_rounded),
                          const SizedBox(width: 8),
                          _MetricCard(
                              label: 'Pinned',
                              value: _stats.pinned.toString(),
                              icon: Icons.push_pin_rounded),
                          const SizedBox(width: 8),
                          _MetricCard(
                              label: 'Favorites',
                              value: _stats.favorites.toString(),
                              icon: Icons.star_rounded),
                          const SizedBox(width: 8),
                          _MetricCard(
                              label: 'Sensitive',
                              value: _stats.sensitive.toString(),
                              icon: Icons.privacy_tip_rounded),
                          const SizedBox(width: 8),
                          _MetricCard(
                              label: 'Last 24h',
                              value: _stats.last24Hours.toString(),
                              icon: Icons.schedule_rounded),
                          const SizedBox(width: 8),
                          _MetricCard(
                            label: 'Mode',
                            value: _monitorEnabled ? 'Monitoring' : 'Manual',
                            icon: _monitorEnabled
                                ? Icons.podcasts_rounded
                                : Icons.touch_app_rounded,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: colorScheme.surfaceContainerLow
                            .withValues(alpha: 0.78),
                        border: Border.all(
                          color: activeFilterCount > 0
                              ? colorScheme.primary.withValues(alpha: 0.55)
                              : colorScheme.outlineVariant,
                          width: activeFilterCount > 0 ? 1.3 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.shadow.withValues(alpha: 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.52,
                        ),
                        child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.tune_rounded,
                                      size: 18,
                                      color: colorScheme.onPrimaryContainer,
                                    ),
                                  ),
                                  Text(
                                    'Filters & Sorting',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  if (activeFilterCount > 0)
                                    Chip(
                                      avatar: const Icon(
                                          Icons.filter_alt_rounded,
                                          size: 16),
                                      label: Text('$activeFilterCount active'),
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
                                    label: const Text('Reset'),
                                  ),
                                  if (_multiSelect)
                                    Chip(
                                        label: Text('$selectedCount selected')),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (compactLayout)
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: _searchController,
                                      onChanged: (_) => _load(),
                                      decoration: InputDecoration(
                                        prefixIcon:
                                            const Icon(Icons.search_rounded),
                                        hintText:
                                            'Search by text, source, type, category, tags',
                                        filled: true,
                                        fillColor: colorScheme.surface,
                                        suffixIcon: hasSearch
                                            ? IconButton(
                                                onPressed: () {
                                                  _searchController.clear();
                                                  _load();
                                                },
                                                icon: const Icon(
                                                    Icons.close_rounded),
                                              )
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        FilledButton.tonalIcon(
                                          onPressed:
                                              _busy ? null : _autoCleanOld,
                                          icon: const Icon(
                                              Icons.auto_delete_rounded),
                                          label: const Text('Auto Clean'),
                                        ),
                                        FilledButton.tonalIcon(
                                          onPressed:
                                              _busy ? null : _clearUnpinned,
                                          icon: const Icon(
                                              Icons.cleaning_services_rounded),
                                          label: const Text('Clear Unpinned'),
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _searchController,
                                        onChanged: (_) => _load(),
                                        decoration: InputDecoration(
                                          prefixIcon:
                                              const Icon(Icons.search_rounded),
                                          hintText:
                                              'Search by text, source, type, category, tags',
                                          filled: true,
                                          fillColor: colorScheme.surface,
                                          suffixIcon: hasSearch
                                              ? IconButton(
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    _load();
                                                  },
                                                  icon: const Icon(
                                                      Icons.close_rounded),
                                                )
                                              : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonalIcon(
                                      onPressed: _busy ? null : _autoCleanOld,
                                      icon:
                                          const Icon(Icons.auto_delete_rounded),
                                      label: const Text('Auto Clean'),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonalIcon(
                                      onPressed: _busy ? null : _clearUnpinned,
                                      icon: const Icon(
                                          Icons.cleaning_services_rounded),
                                      label: const Text('Clear Unpinned'),
                                    ),
                                  ],
                                ),
                              Text(
                                'View Mode',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 8),
                              SegmentedButton<ClipboardViewMode>(
                                segments: const [
                                  ButtonSegment<ClipboardViewMode>(
                                    value: ClipboardViewMode.list,
                                    icon: Icon(Icons.view_stream_rounded),
                                    label: Text('List'),
                                  ),
                                  ButtonSegment<ClipboardViewMode>(
                                    value: ClipboardViewMode.grid,
                                    icon: Icon(Icons.grid_view_rounded),
                                    label: Text('Grid'),
                                  ),
                                  ButtonSegment<ClipboardViewMode>(
                                    value: ClipboardViewMode.masonry,
                                    icon:
                                        Icon(Icons.dashboard_customize_rounded),
                                    label: Text('Masonry'),
                                  ),
                                ],
                                selected: <ClipboardViewMode>{_viewMode},
                                onSelectionChanged: (selection) {
                                  if (selection.isEmpty) {
                                    return;
                                  }
                                  setState(() => _viewMode = selection.first);
                                },
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Quick Toggles',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.push_pin_rounded,
                                        size: 16),
                                    label: const Text('Pinned'),
                                    selected: _pinnedOnly,
                                    onSelected: (value) {
                                      setState(() => _pinnedOnly = value);
                                      _load();
                                    },
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.star_rounded,
                                        size: 16),
                                    label: const Text('Favorites'),
                                    selected: _favoritesOnly,
                                    onSelected: (value) {
                                      setState(() => _favoritesOnly = value);
                                      _load();
                                    },
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.schedule_rounded,
                                        size: 16),
                                    label: const Text('Last 24h'),
                                    selected: _recentOnly,
                                    onSelected: (value) {
                                      setState(() => _recentOnly = value);
                                      _load();
                                    },
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.timeline_rounded,
                                        size: 16),
                                    label: const Text('Recent first'),
                                    selected:
                                        _sortMode == ClipboardSortMode.newest,
                                    onSelected: (value) {
                                      if (!value) {
                                        return;
                                      }
                                      setState(() =>
                                          _sortMode = ClipboardSortMode.newest);
                                      _load();
                                    },
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.lock_rounded,
                                        size: 16),
                                    label: const Text('Private mode'),
                                    selected: _privateMode,
                                    onSelected: (value) =>
                                        setState(() => _privateMode = value),
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(
                                        Icons.visibility_off_rounded,
                                        size: 16),
                                    label: const Text('Hide sensitive'),
                                    selected: _hideSensitive,
                                    onSelected: (value) =>
                                        setState(() => _hideSensitive = value),
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(
                                        Icons.picture_in_picture_rounded,
                                        size: 16),
                                    label: const Text('Floating panel'),
                                    selected: _showFloatingWidget,
                                    onSelected: (value) => setState(
                                        () => _showFloatingWidget = value),
                                  ),
                                  FilterChip(
                                    showCheckmark: false,
                                    avatar: const Icon(Icons.translate_rounded,
                                        size: 16),
                                    label: const Text('Auto translate capture'),
                                    selected: _autoTranslateOnCapture,
                                    onSelected: (value) => setState(
                                        () => _autoTranslateOnCapture = value),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Organization',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 190,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _translateTargetLanguage,
                                      decoration: const InputDecoration(
                                        labelText: 'Translate to',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onChanged: (value) {
                                        if (value == null) {
                                          return;
                                        }
                                        setState(() =>
                                            _translateTargetLanguage = value);
                                      },
                                      items: _translationLanguages.entries
                                          .map(
                                            (entry) => DropdownMenuItem<String>(
                                              value: entry.key,
                                              child: Text(
                                                  '${entry.value} (${entry.key.toUpperCase()})'),
                                            ),
                                          )
                                          .toList(growable: false),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 170,
                                    child: DropdownButtonFormField<String>(
                                      initialValue: _category,
                                      decoration: const InputDecoration(
                                        labelText: 'Category',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onChanged: (value) {
                                        if (value == null) {
                                          return;
                                        }
                                        setState(() => _category = value);
                                        _load();
                                      },
                                      items: _categories
                                          .map((item) => DropdownMenuItem(
                                              value: item, child: Text(item)))
                                          .toList(growable: false),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 170,
                                    child: DropdownButtonFormField<
                                        ClipboardSortMode>(
                                      initialValue: _sortMode,
                                      decoration: const InputDecoration(
                                        labelText: 'Sort by',
                                        border: OutlineInputBorder(),
                                        isDense: true,
                                      ),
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
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_multiSelect) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _toggleSelectAllVisible,
                            icon: Icon(_allVisibleSelected
                                ? Icons.deselect_rounded
                                : Icons.select_all_rounded),
                            label: Text(_allVisibleSelected
                                ? 'Clear visible selection'
                                : 'Select all visible'),
                          ),
                          OutlinedButton.icon(
                            onPressed: selectedCount == 0
                                ? null
                                : () => _bulkPin(true),
                            icon: const Icon(Icons.push_pin_rounded),
                            label: const Text('Pin'),
                          ),
                          OutlinedButton.icon(
                            onPressed: selectedCount == 0
                                ? null
                                : () => _bulkPin(false),
                            icon: const Icon(Icons.push_pin_outlined),
                            label: const Text('Unpin'),
                          ),
                          OutlinedButton.icon(
                            onPressed: selectedCount == 0
                                ? null
                                : () => _bulkFavorite(true),
                            icon: const Icon(Icons.star_rounded),
                            label: const Text('Favorite'),
                          ),
                          OutlinedButton.icon(
                            onPressed: selectedCount == 0
                                ? null
                                : () => _bulkFavorite(false),
                            icon: const Icon(Icons.star_border_rounded),
                            label: const Text('Unfavorite'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                selectedCount == 0 ? null : _bulkCopyMerged,
                            icon: const Icon(Icons.copy_all_rounded),
                            label: const Text('Copy merged'),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                selectedCount == 0 ? null : _bulkShareSelected,
                            icon: const Icon(Icons.share_rounded),
                            label: const Text('Share'),
                          ),
                          OutlinedButton.icon(
                            onPressed: selectedCount == 0 ? null : _bulkDelete,
                            icon: const Icon(Icons.delete_sweep_rounded),
                            label: const Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.03),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: _buildAnimatedContent(),
                      ),
                    ),
                  ],
                ),
              ),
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
      key: ValueKey<String>('flat-$_listStateKey'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _buildAnimatedCard(_items[index], index),
    );
  }

  Widget _buildGridList() {
    return GridView.builder(
      key: ValueKey<String>('grid-$_listStateKey'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 380,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) => _buildAnimatedCard(_items[index], index),
    );
  }

  Widget _buildMasonryList() {
    return MasonryGridView.count(
      key: ValueKey<String>('masonry-$_listStateKey'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: MediaQuery.of(context).size.width < 960 ? 2 : 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      itemCount: _items.length,
      itemBuilder: (context, index) => _buildAnimatedCard(_items[index], index),
    );
  }

  Widget _buildAnimatedCard(ClipboardEntry item, int index) {
    final delayFactor = index > 8 ? 8 : index;
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>('entry-${item.id}-${_listStateKey.hashCode}'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 180 + (delayFactor * 24)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: child,
          ),
        );
      },
      child: _buildEntryCard(item),
    );
  }

  Widget _buildAnimatedContent() {
    if (_isLoading) {
      return const Center(
        key: ValueKey<String>('loading-state'),
        child: CircularProgressIndicator(),
      );
    }
    if (_items.isEmpty) {
      return const Center(
        key: ValueKey<String>('empty-state'),
        child: Text('No clipboard items yet.'),
      );
    }

    return KeyedSubtree(
      key: ValueKey<String>(_listStateKey),
      child: switch (_viewMode) {
        ClipboardViewMode.list => _buildFlatList(),
        ClipboardViewMode.grid => _buildGridList(),
        ClipboardViewMode.masonry => _buildMasonryList(),
      },
    );
  }

  Widget _buildEntryCard(ClipboardEntry item) {
    final scheme = Theme.of(context).colorScheme;
    final compactCard = _viewMode == ClipboardViewMode.grid;
    final sensitiveHidden = _hideSensitive && item.isSensitive;
    final displayText =
        sensitiveHidden ? '•••••••••• (Sensitive hidden)' : item.shortPreview;
    final tagText = item.tags.isEmpty ? null : item.tags.join(' • ');

    final accentColor = item.isPinned
        ? scheme.primary
        : item.isFavorite
            ? scheme.tertiary
            : scheme.outlineVariant;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accentColor.withValues(alpha: 0.55)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _multiSelect
            ? () => _toggleSelected(item.id)
            : () => _copyEntry(item),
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
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(item.type.toUpperCase()),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(item.category),
                        ),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(item.source),
                        ),
                        if (item.isPinned)
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: Icon(Icons.push_pin_rounded, size: 16),
                            label: Text('Pinned'),
                          ),
                        if (item.isFavorite)
                          const Chip(
                            visualDensity: VisualDensity.compact,
                            avatar: Icon(Icons.star_rounded, size: 16),
                            label: Text('Favorite'),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More actions',
                    onSelected: (action) =>
                        _handleEntryMenuAction(item, action),
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                          value: 'quick_replace',
                          child: Text('Quick replace + copy')),
                      PopupMenuItem(
                          value: 'duplicate', child: Text('Duplicate')),
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'share', child: Text('Share')),
                      PopupMenuItem(
                          value: 'ai_rewrite', child: Text('AI rewrite')),
                      PopupMenuItem(
                          value: 'ai_summarize', child: Text('AI summarize')),
                      PopupMenuItem(
                          value: 'ai_translate', child: Text('AI translate')),
                      PopupMenuItem(
                          value: 'context', child: Text('Context action')),
                      PopupMenuDivider(),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (item.type == 'image' && item.imagePath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    constraints:
                        const BoxConstraints(minHeight: 120, maxHeight: 220),
                    color:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                    child: Image.file(
                      File(item.imagePath!),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Image preview unavailable',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        );
                      },
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  ),
                  child: SelectableText(displayText,
                      maxLines: compactCard ? 3 : 5),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    '${item.charCount} chars',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'copied ${item.copyCount}x',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (item.lastCopiedAt != null)
                    Text(
                      'last ${_formatDate(item.lastCopiedAt!)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (!compactCard && tagText != null)
                    Text(
                      'tags: $tagText',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  Text(
                    _formatDate(item.createdAt),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (item.type == 'link' && !sensitiveHidden)
                FutureBuilder<String?>(
                  future: _fetchLinkTitle(item.content),
                  builder: (context, snapshot) {
                    final previewText = snapshot.data?.isNotEmpty == true
                        ? snapshot.data!
                        : _linkPreview(item.content);
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Preview: $previewText',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: compactCard ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  },
                ),
              const SizedBox(height: 10),
              if (compactCard)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Tooltip(
                      message: 'Copy',
                      child: IconButton.filledTonal(
                        onPressed: () => _copyEntry(item),
                        icon: const Icon(Icons.copy_rounded),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Tooltip(
                      message: item.isPinned ? 'Unpin' : 'Pin',
                      child: IconButton(
                        onPressed: () => _togglePin(item),
                        icon: Icon(item.isPinned
                            ? Icons.push_pin_outlined
                            : Icons.push_pin_rounded),
                      ),
                    ),
                    Tooltip(
                      message: item.isFavorite ? 'Unfavorite' : 'Favorite',
                      child: IconButton(
                        onPressed: () => _toggleFavorite(item),
                        icon: Icon(item.isFavorite
                            ? Icons.star_border_rounded
                            : Icons.star_rounded),
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _copyEntry(item),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy'),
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
                  ],
                ),
            ],
          ),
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
