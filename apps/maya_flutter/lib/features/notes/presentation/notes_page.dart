import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/note_local_store.dart';
import '../data/note_repository.dart';
import '../domain/note.dart';

enum NoteLayoutDensity { fullscreen, compact, minimal }

enum EditorPreviewMode { none, auto, markdown, code, html, svg, plain }

enum NotesThemePreset { luminous, ocean, forest, sunset, graphite }

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final NoteRepository _repository = NoteRepository();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _contentFocusNode = FocusNode();

  List<Note> _notes = const <Note>[];
  NoteStats _stats = const NoteStats(
    total: 0,
    pinned: 0,
    favorites: 0,
    archived: 0,
    trashed: 0,
    recent: 0,
  );
  Note? _selected;
  List<int> _openTabIds = <int>[];
  final Set<String> _collapsedCategories = <String>{};

  bool _loading = true;
  bool _saving = false;
  bool _pinnedOnly = false;
  bool _favoritesOnly = false;
  bool _includeArchived = false;
  final bool _trashedOnly = false;
  bool _focusMode = false;
  bool _showEditorToolbar = true;
  bool _showMenuBar = true;
  bool _isListCollapsed = false;
  bool _splitEditor = false;
  bool _showPrimaryRail = true;
  double _editorFontSize = 15;
  double _editorLineHeight = 1.4;
  final String _category = 'All';
  NoteSortMode _sortMode = NoteSortMode.updatedNewest;
  NoteLayoutDensity _layoutDensity = NoteLayoutDensity.compact;
  EditorPreviewMode _previewMode = EditorPreviewMode.auto;
  NotesThemePreset _themePreset = NotesThemePreset.luminous;
  Timer? _autosaveTimer;

  static const String _prefEditorFont = 'notes.editor.font';
  static const String _prefEditorHeight = 'notes.editor.height';
  static const String _prefFocusMode = 'notes.editor.focus';
  static const String _prefToolbar = 'notes.editor.toolbar';
  static const String _prefSplit = 'notes.editor.split';
  static const String _prefPreview = 'notes.editor.preview';
  static const String _prefListCollapsed = 'notes.list.collapsed';
  static const String _prefLayoutDensity = 'notes.layout.density';
  static const String _prefThemePreset = 'notes.theme.preset';

  static const List<String> _categories = <String>[
    'All',
    'General',
    'Work',
    'Personal',
    'Ideas',
    'Meeting',
    'Task',
  ];

  static const List<MapEntry<String, int>> _colorOptions =
      <MapEntry<String, int>>[
    MapEntry<String, int>('Default', 0xFFFFFFFF),
    MapEntry<String, int>('Amber', 0xFFFFF8E1),
    MapEntry<String, int>('Mint', 0xFFE8F5E9),
    MapEntry<String, int>('Sky', 0xFFE3F2FD),
    MapEntry<String, int>('Rose', 0xFFFFEBEE),
    MapEntry<String, int>('Lavender', 0xFFF3E5F5),
  ];

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_onEditorChanged);
    _contentController.addListener(_onEditorChanged);
    _contentController.addListener(_onContentLiveChanged);
    _tagsController.addListener(_onEditorChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    _searchController.dispose();
    _titleController.dispose();
    _contentController.dispose();
    _tagsController.dispose();
    _searchFocusNode.dispose();
    _contentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _loadPreferences();
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
    if (!mounted) {
      return;
    }
    setState(() => _loading = false);
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _editorFontSize = prefs.getDouble(_prefEditorFont) ?? _editorFontSize;
    _editorLineHeight = prefs.getDouble(_prefEditorHeight) ?? _editorLineHeight;
    _focusMode = prefs.getBool(_prefFocusMode) ?? _focusMode;
    _showEditorToolbar = prefs.getBool(_prefToolbar) ?? _showEditorToolbar;
    _splitEditor = prefs.getBool(_prefSplit) ?? _splitEditor;
    _isListCollapsed = prefs.getBool(_prefListCollapsed) ?? _isListCollapsed;
    _previewMode = EditorPreviewMode.values[
        (prefs.getInt(_prefPreview) ?? _previewMode.index)
            .clamp(0, EditorPreviewMode.values.length - 1)];
    _layoutDensity = NoteLayoutDensity.values[
        (prefs.getInt(_prefLayoutDensity) ?? _layoutDensity.index)
            .clamp(0, NoteLayoutDensity.values.length - 1)];
    _themePreset = NotesThemePreset.values[
        (prefs.getInt(_prefThemePreset) ?? _themePreset.index)
            .clamp(0, NotesThemePreset.values.length - 1)];
  }

  Future<void> _savePreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefEditorFont, _editorFontSize);
    await prefs.setDouble(_prefEditorHeight, _editorLineHeight);
    await prefs.setBool(_prefFocusMode, _focusMode);
    await prefs.setBool(_prefToolbar, _showEditorToolbar);
    await prefs.setBool(_prefSplit, _splitEditor);
    await prefs.setInt(_prefPreview, _previewMode.index);
    await prefs.setBool(_prefListCollapsed, _isListCollapsed);
    await prefs.setInt(_prefLayoutDensity, _layoutDensity.index);
    await prefs.setInt(_prefThemePreset, _themePreset.index);
  }

  Future<void> _load() async {
    final items = await _repository.list(
      query: _searchController.text,
      category: _category,
      pinnedOnly: _pinnedOnly,
      favoritesOnly: _favoritesOnly,
      includeArchived: _includeArchived,
      includeTrashed: true,
      trashedOnly: _trashedOnly,
      sortMode: _sortMode,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _notes = items;
      _openTabIds = _openTabIds
          .where((id) => items.any((item) => item.id == id))
          .toList(growable: false);
      if (_selected != null) {
        final refreshed = items.where((n) => n.id == _selected!.id).toList();
        if (refreshed.isEmpty) {
          if (_openTabIds.isNotEmpty) {
            final fallback =
                items.where((item) => item.id == _openTabIds.last).toList();
            if (fallback.isNotEmpty) {
              _selected = fallback.first;
              _titleController.text = _selected!.title;
              _contentController.text = _selected!.content;
              _tagsController.text = _selected!.tags.join(', ');
              return;
            }
          }
          _selected = null;
          _titleController.clear();
          _contentController.clear();
          _tagsController.clear();
        } else {
          _selected = refreshed.first;
        }
      }
    });
  }

  Future<void> _loadStats() async {
    final stats = await _repository.stats();
    if (!mounted) {
      return;
    }
    setState(() => _stats = stats);
  }

  Future<void> _createNote() async {
    final created = await _repository.create(
      title: 'Untitled',
      content: '',
      category: _category == 'All' ? 'General' : _category,
      color: _colorOptions.first.value,
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
    _select(created.id);
  }

  void _select(int id) {
    final note = _notes.firstWhere((item) => item.id == id);
    _autosaveTimer?.cancel();
    setState(() {
      _selected = note;
      if (!_openTabIds.contains(id)) {
        _openTabIds = <int>[..._openTabIds, id];
      }
      _titleController.text = note.title;
      _contentController.text = note.content;
      _tagsController.text = note.tags.join(', ');
    });
  }

  void _closeTab(int id) {
    if (!_openTabIds.contains(id)) {
      return;
    }
    setState(() {
      _openTabIds = _openTabIds.where((tabId) => tabId != id).toList();
      if (_selected?.id == id) {
        if (_openTabIds.isEmpty) {
          _selected = null;
          _titleController.clear();
          _contentController.clear();
          _tagsController.clear();
        } else {
          final next =
              _notes.where((item) => item.id == _openTabIds.last).toList();
          if (next.isNotEmpty) {
            _selected = next.first;
            _titleController.text = _selected!.title;
            _contentController.text = _selected!.content;
            _tagsController.text = _selected!.tags.join(', ');
          }
        }
      }
    });
  }

  void _onEditorChanged() {
    if (_selected == null || _saving || _selected!.deletedAt != null) {
      return;
    }
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 450), () {
      _saveSelected();
    });
  }

  void _onContentLiveChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _setFocusMode(bool value) async {
    setState(() => _focusMode = value);
    await _savePreferences();
  }

  Future<void> _setToolbarVisible(bool value) async {
    setState(() => _showEditorToolbar = value);
    await _savePreferences();
  }

  Future<void> _setSplitEditor(bool value) async {
    setState(() => _splitEditor = value);
    await _savePreferences();
  }

  Future<void> _setListCollapsed(bool value) async {
    setState(() => _isListCollapsed = value);
    await _savePreferences();
  }

  Future<void> _setLayoutDensity(NoteLayoutDensity density) async {
    setState(() => _layoutDensity = density);
    await _savePreferences();
  }

  Future<void> _setThemePreset(NotesThemePreset preset) async {
    setState(() => _themePreset = preset);
    await _savePreferences();
  }

  Future<void> _setPreviewMode(EditorPreviewMode mode) async {
    setState(() => _previewMode = mode);
    await _savePreferences();
  }

  Future<void> _setEditorFontSize(double value) async {
    setState(() => _editorFontSize = value);
    await _savePreferences();
  }

  Future<void> _setEditorLineHeight(double value) async {
    setState(() => _editorLineHeight = value);
    await _savePreferences();
  }

  void _focusSearch() {
    _searchFocusNode.requestFocus();
  }

  void _toggleBoldShortcut() {
    _wrapSelection(prefix: '**', suffix: '**', fallback: 'bold');
    _contentFocusNode.requestFocus();
  }

  void _toggleCodeShortcut() {
    _wrapSelection(prefix: '`', suffix: '`', fallback: 'code');
    _contentFocusNode.requestFocus();
  }

  void _orderedListShortcut() {
    _insertAtCursor('\n1. List item');
    _contentFocusNode.requestFocus();
  }

  EditorPreviewMode _resolvedPreviewMode(String content) {
    if (_previewMode != EditorPreviewMode.auto) {
      return _previewMode;
    }
    final title = _titleController.text.toLowerCase();
    final normalized = content.trimLeft();
    if (title.endsWith('.md') || normalized.startsWith('# ')) {
      return EditorPreviewMode.markdown;
    }
    if (title.endsWith('.svg') || normalized.startsWith('<svg')) {
      return EditorPreviewMode.svg;
    }
    if (title.endsWith('.html') ||
        title.endsWith('.htm') ||
        normalized.startsWith('<!DOCTYPE html') ||
        normalized.startsWith('<html')) {
      return EditorPreviewMode.html;
    }
    if (title.endsWith('.dart') ||
        title.endsWith('.js') ||
        title.endsWith('.ts') ||
        title.endsWith('.py') ||
        title.endsWith('.rs') ||
        content.contains('class ') ||
        content.contains('function ') ||
        content.contains('import ')) {
      return EditorPreviewMode.code;
    }
    return EditorPreviewMode.plain;
  }

  Future<void> _handleTopMenuAction(String action) async {
    switch (action) {
      case 'new':
        await _createNote();
        return;
      case 'save':
        await _saveSelected();
        return;
      case 'delete':
        await _deleteSelected();
        return;
      case 'restore':
        await _restoreSelected();
        return;
      case 'importJson':
        await _importJson();
        return;
      case 'importMd':
        await _importMarkdown();
        return;
      case 'exportJson':
        await _exportJson();
        return;
      case 'exportMd':
        await _exportMarkdown();
        return;
      case 'purge':
        await _purgeTrash();
        return;
      case 'toggleList':
        await _setListCollapsed(!_isListCollapsed);
        return;
      case 'toggleSplit':
        await _setSplitEditor(!_splitEditor);
        return;
      case 'toggleToolbar':
        await _setToolbarVisible(!_showEditorToolbar);
        return;
      case 'toggleFocus':
        await _setFocusMode(!_focusMode);
        return;
      case 'themeOcean':
        await _setThemePreset(NotesThemePreset.ocean);
        return;
      case 'themeLuminous':
        await _setThemePreset(NotesThemePreset.luminous);
        return;
      case 'themeForest':
        await _setThemePreset(NotesThemePreset.forest);
        return;
      case 'themeSunset':
        await _setThemePreset(NotesThemePreset.sunset);
        return;
      case 'themeGraphite':
        await _setThemePreset(NotesThemePreset.graphite);
        return;
      case 'layoutFullscreen':
        await _setLayoutDensity(NoteLayoutDensity.fullscreen);
        return;
      case 'layoutCompact':
        await _setLayoutDensity(NoteLayoutDensity.compact);
        return;
      case 'layoutMinimal':
        await _setLayoutDensity(NoteLayoutDensity.minimal);
        return;
      case 'previewAuto':
        await _setPreviewMode(EditorPreviewMode.auto);
        return;
      case 'previewMarkdown':
        await _setPreviewMode(EditorPreviewMode.markdown);
        return;
      case 'previewCode':
        await _setPreviewMode(EditorPreviewMode.code);
        return;
      case 'previewHtml':
        await _setPreviewMode(EditorPreviewMode.html);
        return;
      case 'previewSvg':
        await _setPreviewMode(EditorPreviewMode.svg);
        return;
      case 'previewPlain':
        await _setPreviewMode(EditorPreviewMode.plain);
        return;
      case 'search':
        _focusSearch();
        return;
    }
  }

  Future<void> _saveSelected() async {
    final current = _selected;
    if (current == null) {
      return;
    }

    final tags = _parseTags(_tagsController.text);
    final updated = current.copyWith(
      title: _titleController.text.trim().isEmpty
          ? 'Untitled'
          : _titleController.text.trim(),
      content: _contentController.text,
      tags: tags,
      updatedAt: DateTime.now(),
    );

    setState(() => _saving = true);
    try {
      await _repository.save(updated);
      await Future.wait(<Future<void>>[_load(), _loadStats()]);
      if (!mounted) {
        return;
      }
      final refreshed = _notes.where((n) => n.id == updated.id).toList();
      if (refreshed.isNotEmpty) {
        setState(() => _selected = refreshed.first);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _togglePin() async {
    final current = _selected;
    if (current == null) {
      return;
    }
    await _repository.save(
      current.copyWith(isPinned: !current.isPinned, updatedAt: DateTime.now()),
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _toggleFavorite() async {
    final current = _selected;
    if (current == null) {
      return;
    }
    await _repository.save(
      current.copyWith(
        isFavorite: !current.isFavorite,
        updatedAt: DateTime.now(),
      ),
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _toggleArchived() async {
    final current = _selected;
    if (current == null) {
      return;
    }
    await _repository.save(
      current.copyWith(
        isArchived: !current.isArchived,
        updatedAt: DateTime.now(),
      ),
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _deleteSelected() async {
    final current = _selected;
    if (current == null) {
      return;
    }
    if (current.deletedAt == null) {
      await _repository.moveToTrash(current);
    } else {
      await _repository.delete(current);
    }
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _restoreSelected() async {
    final current = _selected;
    if (current == null || current.deletedAt == null) {
      return;
    }
    await _repository.restoreFromTrash(current);
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _purgeTrash() async {
    await _repository.purgeTrash();
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _importJson() async {
    const typeGroup = XTypeGroup(label: 'json', extensions: ['json']);
    final file = await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (file == null) {
      return;
    }
    final raw = await File(file.path).readAsString();
    final imported = await _repository.importJson(raw);
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported $imported notes from JSON.')),
    );
  }

  Future<void> _importMarkdown() async {
    const typeGroup = XTypeGroup(label: 'markdown', extensions: ['md']);
    final file = await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (file == null) {
      return;
    }
    final raw = await File(file.path).readAsString();
    final imported = await _repository.importMarkdown(raw);
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported $imported notes from Markdown.')),
    );
  }

  Future<void> _exportJson() async {
    final notes = await _repository.list(
      includeArchived: true,
      includeTrashed: true,
      trashedOnly: false,
    );
    final payload = _repository.exportJson(notes);
    final location = await getSaveLocation(
      suggestedName: 'maya_notes_export.json',
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'json', extensions: ['json']),
      ],
    );
    if (location == null) {
      return;
    }
    await File(location.path).writeAsString(payload, flush: true);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notes exported to JSON.')),
    );
  }

  Future<void> _exportMarkdown() async {
    final notes = await _repository.list(
      includeArchived: true,
      includeTrashed: true,
      trashedOnly: false,
    );
    final payload = _repository.exportMarkdown(notes);
    final location = await getSaveLocation(
      suggestedName: 'maya_notes_export.md',
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'markdown', extensions: ['md']),
      ],
    );
    if (location == null) {
      return;
    }
    await File(location.path).writeAsString(payload, flush: true);
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notes exported to Markdown.')),
    );
  }

  Future<void> _updateCategory(String category) async {
    final current = _selected;
    if (current == null) {
      return;
    }
    await _repository.save(
      current.copyWith(category: category, updatedAt: DateTime.now()),
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  Future<void> _updateColor(int color) async {
    final current = _selected;
    if (current == null) {
      return;
    }
    await _repository.save(
      current.copyWith(color: color, updatedAt: DateTime.now()),
    );
    await Future.wait(<Future<void>>[_load(), _loadStats()]);
  }

  void _insertAtCursor(String text) {
    final value = _contentController.value;
    final selection = value.selection;
    final start = selection.start;
    final end = selection.end;
    if (start < 0 || end < 0) {
      _contentController.text += text;
      return;
    }
    final newText = value.text.replaceRange(start, end, text);
    final cursor = start + text.length;
    _contentController.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  void _wrapSelection({
    required String prefix,
    required String suffix,
    String fallback = 'text',
  }) {
    final value = _contentController.value;
    final selection = value.selection;
    final start = selection.start;
    final end = selection.end;
    if (start < 0 || end < 0) {
      _insertAtCursor('$prefix$fallback$suffix');
      return;
    }
    final picked = start == end ? fallback : value.text.substring(start, end);
    final replacement = '$prefix$picked$suffix';
    final newText = value.text.replaceRange(start, end, replacement);
    final cursor = start + replacement.length;
    _contentController.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  int _countWords(String text) {
    final normalized = text.trim();
    if (normalized.isEmpty) {
      return 0;
    }
    return normalized.split(RegExp(r'\s+')).length;
  }

  int _estimateReadingMinutes(String text) {
    final words = _countWords(text);
    if (words == 0) {
      return 0;
    }
    return (words / 200).ceil();
  }

  List<String> _parseTags(String csv) {
    return csv
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final theme = _notesThemeForPreset(_themePreset, Theme.of(context));
    final isWide = MediaQuery.sizeOf(context).width >= 960;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyB, control: true):
            _toggleBoldShortcut,
        const SingleActivator(LogicalKeyboardKey.backquote, control: true):
            _toggleCodeShortcut,
        const SingleActivator(
          LogicalKeyboardKey.digit7,
          control: true,
          shift: true,
        ): _orderedListShortcut,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          _saveSelected();
        },
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _focusSearch,
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          _createNote();
        },
      },
      child: Focus(
        autofocus: true,
        child: Container(
          decoration: BoxDecoration(
            gradient: theme.backgroundGradient,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildWindowToolbar(context, theme),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: theme.panelBorderColor),
                      gradient: theme.workspaceGradient,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: theme.shadowColor.withValues(alpha: 0.24),
                          blurRadius: 28,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Row(
                      children: <Widget>[
                        if (_showPrimaryRail) _buildPrimaryRail(context, theme),
                        if (isWide && !_isListCollapsed)
                          SizedBox(
                            width: 320,
                            child: _buildExplorerPane(context, theme),
                          ),
                        if (isWide && _isListCollapsed)
                          Container(
                            width: 52,
                            decoration: BoxDecoration(
                              color: theme.listPanelColor,
                              border: Border(
                                right:
                                    BorderSide(color: theme.panelBorderColor),
                              ),
                            ),
                            child: IconButton(
                              icon: const Icon(Icons.chevron_right_rounded),
                              onPressed: () => _setListCollapsed(false),
                              tooltip: 'Expand Explorer',
                            ),
                          ),
                        Expanded(
                          child: Column(
                            children: <Widget>[
                              _buildEditorTabs(theme),
                              Expanded(
                                child: isWide
                                    ? _buildEditor(context, theme)
                                    : Column(
                                        children: <Widget>[
                                          if (!_isListCollapsed)
                                            Expanded(
                                              flex: 2,
                                              child: _buildExplorerPane(
                                                context,
                                                theme,
                                              ),
                                            ),
                                          Expanded(
                                            flex: 4,
                                            child: _buildEditor(context, theme),
                                          ),
                                        ],
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWindowToolbar(BuildContext context, _NotesTheme theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: theme.toolbarGradient,
        border: Border.all(color: theme.panelBorderColor),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: theme.shadowColor.withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const Icon(Icons.circle, size: 12, color: Color(0xFFFF5F57)),
          const SizedBox(width: 6),
          const Icon(Icons.circle, size: 12, color: Color(0xFFFEBB2E)),
          const SizedBox(width: 6),
          const Icon(Icons.circle, size: 12, color: Color(0xFF28C840)),
          const SizedBox(width: 12),
          Icon(Icons.space_dashboard_rounded, color: theme.iconColor),
          const SizedBox(width: 8),
          Text(
            'notes_workspace',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                  color: theme.textColor,
                ),
          ),
          const SizedBox(width: 16),
          if (_showMenuBar)
            Row(
              children: <Widget>[
                _menuItem(context, theme, 'File', <PopupMenuEntry<String>>[
                  const PopupMenuItem(value: 'new', child: Text('New Note')),
                  const PopupMenuItem(value: 'save', child: Text('Save')),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  const PopupMenuItem(value: 'restore', child: Text('Restore')),
                ]),
                _menuItem(context, theme, 'Data', <PopupMenuEntry<String>>[
                  const PopupMenuItem(
                    value: 'importJson',
                    child: Text('Import JSON'),
                  ),
                  const PopupMenuItem(
                    value: 'importMd',
                    child: Text('Import Markdown'),
                  ),
                  const PopupMenuItem(
                    value: 'exportJson',
                    child: Text('Export JSON'),
                  ),
                  const PopupMenuItem(
                    value: 'exportMd',
                    child: Text('Export Markdown'),
                  ),
                ]),
                _menuItem(context, theme, 'View', <PopupMenuEntry<String>>[
                  PopupMenuItem(
                    value: 'toggleList',
                    child: Text(_isListCollapsed
                        ? 'Expand Explorer'
                        : 'Collapse Explorer'),
                  ),
                  PopupMenuItem(
                    value: 'toggleSplit',
                    child:
                        Text(_splitEditor ? 'Disable Split' : 'Enable Split'),
                  ),
                  PopupMenuItem(
                    value: 'toggleToolbar',
                    child: Text(
                        _showEditorToolbar ? 'Hide Toolbar' : 'Show Toolbar'),
                  ),
                ]),
                _menuItem(context, theme, 'Theme', <PopupMenuEntry<String>>[
                  const PopupMenuItem(
                    value: 'themeLuminous',
                    child: Text('Luminous Professionalism'),
                  ),
                  const PopupMenuItem(
                    value: 'themeOcean',
                    child: Text('Ocean'),
                  ),
                  const PopupMenuItem(
                    value: 'themeForest',
                    child: Text('Forest'),
                  ),
                  const PopupMenuItem(
                    value: 'themeSunset',
                    child: Text('Sunset'),
                  ),
                  const PopupMenuItem(
                    value: 'themeGraphite',
                    child: Text('Graphite'),
                  ),
                ]),
              ],
            ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search notes, tags, categories',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () async {
                          _searchController.clear();
                          await _load();
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: theme.searchBarColor,
              ),
            ),
          ),
          IconButton(
            tooltip: _showMenuBar ? 'Compact menu bar' : 'Expand menu bar',
            onPressed: () => setState(() => _showMenuBar = !_showMenuBar),
            icon: Icon(
                _showMenuBar ? Icons.unfold_less_rounded : Icons.menu_rounded),
          ),
          IconButton(
            tooltip: _showPrimaryRail ? 'Hide side rail' : 'Show side rail',
            onPressed: () =>
                setState(() => _showPrimaryRail = !_showPrimaryRail),
            icon: Icon(
              _showPrimaryRail
                  ? Icons.vertical_split_rounded
                  : Icons.view_sidebar_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuItem(
    BuildContext context,
    _NotesTheme theme,
    String title,
    List<PopupMenuEntry<String>> items,
  ) {
    return PopupMenuButton<String>(
      onSelected: (value) => _handleTopMenuAction(value),
      itemBuilder: (_) => items,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
        ),
      ),
    );
  }

  Widget _buildPrimaryRail(BuildContext context, _NotesTheme theme) {
    return Container(
      width: 56,
      decoration: BoxDecoration(
        gradient: theme.railGradient,
        border: Border(right: BorderSide(color: theme.panelBorderColor)),
      ),
      child: Column(
        children: <Widget>[
          IconButton(
            onPressed: _createNote,
            icon: Icon(Icons.note_add_rounded, color: theme.iconColor),
            tooltip: 'New note',
          ),
          IconButton(
            onPressed: _selected == null ? null : _saveSelected,
            icon: Icon(Icons.save_rounded, color: theme.iconColor),
            tooltip: 'Save',
          ),
          IconButton(
            onPressed: () => _setListCollapsed(!_isListCollapsed),
            icon: Icon(Icons.folder_rounded, color: theme.iconColor),
            tooltip: _isListCollapsed ? 'Show explorer' : 'Hide explorer',
          ),
          IconButton(
            onPressed: () => _setSplitEditor(!_splitEditor),
            icon: Icon(Icons.splitscreen_rounded, color: theme.iconColor),
            tooltip: 'Split editor',
          ),
          IconButton(
            onPressed: _selected == null ? null : _deleteSelected,
            icon: Icon(Icons.delete_rounded, color: theme.iconColor),
            tooltip: 'Delete note',
          ),
          const Divider(height: 1),
          const SizedBox(height: 8),
          RotatedBox(
            quarterTurns: 3,
            child: Text(
              'NOTES',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                    color: theme.mutedTextColor,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplorerPane(BuildContext context, _NotesTheme theme) {
    final groups = <String, List<Note>>{};
    for (final note in _notes) {
      groups.putIfAbsent(note.category, () => <Note>[]).add(note);
    }
    final categories = groups.keys.toList(growable: false)..sort();

    return Container(
      decoration: BoxDecoration(
        gradient: theme.explorerGradient,
        border: Border(right: BorderSide(color: theme.panelBorderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(
              children: <Widget>[
                Icon(Icons.folder_open_rounded,
                    size: 18, color: theme.iconColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Explorer',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.textColor,
                        ),
                  ),
                ),
                DropdownButtonHideUnderline(
                  child: DropdownButton<NoteSortMode>(
                    value: _sortMode,
                    isDense: true,
                    items: const <DropdownMenuItem<NoteSortMode>>[
                      DropdownMenuItem(
                        value: NoteSortMode.updatedNewest,
                        child: Text('Updated'),
                      ),
                      DropdownMenuItem(
                        value: NoteSortMode.createdNewest,
                        child: Text('Created'),
                      ),
                      DropdownMenuItem(
                        value: NoteSortMode.alphabetical,
                        child: Text('A-Z'),
                      ),
                    ],
                    onChanged: (value) async {
                      if (value == null) {
                        return;
                      }
                      setState(() => _sortMode = value);
                      await _load();
                    },
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                FilterChip(
                  label: const Text('Pinned'),
                  selected: _pinnedOnly,
                  onSelected: (value) async {
                    setState(() => _pinnedOnly = value);
                    await _load();
                  },
                ),
                FilterChip(
                  label: const Text('Fav'),
                  selected: _favoritesOnly,
                  onSelected: (value) async {
                    setState(() => _favoritesOnly = value);
                    await _load();
                  },
                ),
                FilterChip(
                  label: const Text('Archived'),
                  selected: _includeArchived,
                  onSelected: (value) async {
                    setState(() => _includeArchived = value);
                    await _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: <Widget>[
                for (final category in categories)
                  _buildExplorerGroup(
                    context,
                    category,
                    groups[category]!,
                    theme,
                  ),
                if (_notes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No notes found.'),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: theme.edgeColor)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${_stats.total} notes',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: theme.mutedTextColor,
                        ),
                  ),
                ),
                Text(
                  '${_stats.recent} recent',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: theme.mutedTextColor,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplorerGroup(
    BuildContext context,
    String category,
    List<Note> notes,
    _NotesTheme theme,
  ) {
    final isCollapsed = _collapsedCategories.contains(category);
    final isMinimal = _layoutDensity == NoteLayoutDensity.minimal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        InkWell(
          onTap: () {
            setState(() {
              if (isCollapsed) {
                _collapsedCategories.remove(category);
              } else {
                _collapsedCategories.add(category);
              }
            });
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Row(
              children: <Widget>[
                Icon(
                  isCollapsed
                      ? Icons.chevron_right_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: theme.iconColor,
                ),
                Icon(Icons.folder_rounded, size: 16, color: theme.iconColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    category,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.textColor,
                        ),
                  ),
                ),
                Text(
                  '${notes.length}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: theme.mutedTextColor,
                      ),
                ),
              ],
            ),
          ),
        ),
        if (!isCollapsed)
          for (final item in notes)
            InkWell(
              onTap: () => _select(item.id),
              onSecondaryTapDown: (details) async {
                final action = await showMenu<String>(
                  context: context,
                  position: RelativeRect.fromLTRB(
                    details.globalPosition.dx,
                    details.globalPosition.dy,
                    details.globalPosition.dx,
                    details.globalPosition.dy,
                  ),
                  items: const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'select', child: Text('Open')),
                    PopupMenuItem<String>(
                        value: 'pin', child: Text('Toggle Pin')),
                    PopupMenuItem<String>(
                        value: 'favorite', child: Text('Toggle Favorite')),
                    PopupMenuDivider(),
                    PopupMenuItem<String>(
                        value: 'delete', child: Text('Delete')),
                  ],
                );
                if (action == null) {
                  return;
                }
                _select(item.id);
                switch (action) {
                  case 'select':
                    return;
                  case 'pin':
                    await _togglePin();
                    return;
                  case 'favorite':
                    await _toggleFavorite();
                    return;
                  case 'delete':
                    await _deleteSelected();
                    return;
                }
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _selected?.id == item.id
                      ? theme.listSelectedColor.withValues(alpha: 0.95)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: _selected?.id == item.id
                      ? Border(
                          left: BorderSide(
                            color: theme.accentColor,
                            width: 2,
                          ),
                        )
                      : null,
                ),
                padding: const EdgeInsets.fromLTRB(26, 6, 8, 6),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.description_rounded,
                      size: isMinimal ? 14 : 16,
                      color: theme.iconColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: _selected?.id == item.id
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: theme.textColor,
                        ),
                      ),
                    ),
                    if (item.isPinned)
                      Icon(Icons.push_pin_rounded,
                          size: 14, color: theme.iconColor),
                    if (item.isFavorite)
                      Icon(Icons.star_rounded,
                          size: 14, color: theme.iconColor),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildEditorTabs(_NotesTheme theme) {
    final openNotes = _openTabIds
        .map((id) => _notes.where((item) => item.id == id).toList())
        .where((entries) => entries.isNotEmpty)
        .map((entries) => entries.first)
        .toList(growable: false);

    return Container(
      height: 44,
      decoration: BoxDecoration(
        gradient: theme.tabBarGradient,
        border: Border(
          bottom: BorderSide(color: theme.panelBorderColor),
        ),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: <Widget>[
          for (final note in openNotes)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              decoration: BoxDecoration(
                color: _selected?.id == note.id
                    ? theme.activeTabColor
                    : theme.inactiveTabColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.panelBorderColor),
                boxShadow: _selected?.id == note.id
                    ? <BoxShadow>[
                        BoxShadow(
                          color: theme.accentColor.withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: InkWell(
                onTap: () => _select(note.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.description_outlined,
                          size: 14, color: theme.iconColor),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Text(
                          note.title,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: theme.textColor,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _closeTab(note.id),
                        child: Icon(Icons.close_rounded,
                            size: 14, color: theme.iconColor),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (openNotes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Text('No open notes. Select one from Explorer.'),
            ),
        ],
      ),
    );
  }

  Widget _buildEditor(BuildContext context, _NotesTheme theme) {
    final selected = _selected;
    if (selected == null) {
      return const Card(
        child: Center(child: Text('Select a note or create a new one.')),
      );
    }

    final isDeleted = selected.deletedAt != null;
    final canEdit = !isDeleted;
    final colorScheme = Theme.of(context).colorScheme;
    final words = _countWords(_contentController.text);
    final chars = _contentController.text.trim().isEmpty
        ? 0
        : _contentController.text.length;
    final readMinutes = _estimateReadingMinutes(_contentController.text);
    final activePreviewMode = _resolvedPreviewMode(_contentController.text);
    final editorPane = _buildEditorPane(context, canEdit, colorScheme, theme);
    final previewPane = _buildPreviewPane(
      context,
      activePreviewMode,
      _contentController.text,
      theme,
    );

    return Card(
      color: theme.editorPanelColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  colors: <Color>[
                    Color(selected.color).withValues(alpha: 0.28),
                    theme.accentColor.withValues(alpha: 0.18),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: theme.panelBorderColor),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  IconButton(
                    tooltip: selected.isPinned ? 'Unpin' : 'Pin',
                    onPressed: canEdit ? _togglePin : null,
                    icon: Icon(
                      selected.isPinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                    ),
                  ),
                  IconButton(
                    tooltip: selected.isFavorite ? 'Unfavorite' : 'Favorite',
                    onPressed: canEdit ? _toggleFavorite : null,
                    icon: Icon(
                      selected.isFavorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: selected.isArchived ? 'Unarchive' : 'Archive',
                    onPressed: canEdit ? _toggleArchived : null,
                    icon: Icon(
                      selected.isArchived
                          ? Icons.unarchive_rounded
                          : Icons.archive_rounded,
                    ),
                  ),
                  DropdownButton<String>(
                    value: selected.category,
                    items: _categories
                        .where((item) => item != 'All')
                        .map((item) => DropdownMenuItem<String>(
                              value: item,
                              child: Text(item),
                            ))
                        .toList(growable: false),
                    onChanged: (value) {
                      if (value != null && canEdit) {
                        _updateCategory(value);
                      }
                    },
                  ),
                  DropdownButton<int>(
                    value: selected.color,
                    items: _colorOptions
                        .map((entry) => DropdownMenuItem<int>(
                              value: entry.value,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Color(entry.value),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: colorScheme.outlineVariant,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(entry.key),
                                ],
                              ),
                            ))
                        .toList(growable: false),
                    onChanged: (value) {
                      if (value != null && canEdit) {
                        _updateColor(value);
                      }
                    },
                  ),
                  DropdownButton<EditorPreviewMode>(
                    value: _previewMode,
                    items: EditorPreviewMode.values
                        .map(
                          (mode) => DropdownMenuItem<EditorPreviewMode>(
                            value: mode,
                            child: Text(mode.name.toUpperCase()),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) {
                      if (value != null) {
                        _setPreviewMode(value);
                      }
                    },
                  ),
                  FilterChip(
                    label: const Text('Focus mode'),
                    selected: _focusMode,
                    onSelected: (_) => _setFocusMode(!_focusMode),
                  ),
                  FilterChip(
                    label: const Text('Toolbar'),
                    selected: _showEditorToolbar,
                    onSelected: (_) => _setToolbarVisible(!_showEditorToolbar),
                  ),
                  FilterChip(
                    label: const Text('Split preview'),
                    selected: _splitEditor,
                    onSelected: (_) => _setSplitEditor(!_splitEditor),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              enabled: canEdit,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: theme.textColor,
                  ),
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            if (_showEditorToolbar) ...<Widget>[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _wrapSelection(
                                prefix: '# ',
                                suffix: '',
                                fallback: 'Heading',
                              )
                          : null,
                      icon: const Icon(Icons.title_rounded),
                      label: const Text('H1'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _insertAtCursor('\n- List item')
                          : null,
                      icon: const Icon(Icons.format_list_bulleted_rounded),
                      label: const Text('List'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _insertAtCursor('\n- [ ] Task')
                          : null,
                      icon: const Icon(Icons.checklist_rounded),
                      label: const Text('Task'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _wrapSelection(
                                prefix: '**',
                                suffix: '**',
                                fallback: 'bold',
                              )
                          : null,
                      icon: const Icon(Icons.format_bold_rounded),
                      label: const Text('Bold'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _wrapSelection(
                                prefix: '`',
                                suffix: '`',
                                fallback: 'code',
                              )
                          : null,
                      icon: const Icon(Icons.code_rounded),
                      label: const Text('Code'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed:
                          canEdit ? () => _insertAtCursor('\n> Quote') : null,
                      icon: const Icon(Icons.format_quote_rounded),
                      label: const Text('Quote'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: canEdit
                          ? () => _insertAtCursor(
                                '\n\n${DateTime.now().toLocal().toIso8601String().substring(0, 16).replaceFirst('T', ' ')}\n',
                              )
                          : null,
                      icon: const Icon(Icons.schedule_rounded),
                      label: const Text('Timestamp'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 190,
                    child: Row(
                      children: <Widget>[
                        const Text('Font'),
                        Expanded(
                          child: Slider(
                            value: _editorFontSize,
                            min: 13,
                            max: 22,
                            divisions: 9,
                            label: _editorFontSize.toStringAsFixed(0),
                            onChanged: (value) {
                              _setEditorFontSize(value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 220,
                    child: Row(
                      children: <Widget>[
                        const Text('Line height'),
                        Expanded(
                          child: Slider(
                            value: _editorLineHeight,
                            min: 1.1,
                            max: 1.9,
                            divisions: 8,
                            label: _editorLineHeight.toStringAsFixed(1),
                            onChanged: (value) {
                              _setEditorLineHeight(value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Expanded(
              child: _splitEditor
                  ? Row(
                      children: <Widget>[
                        Expanded(child: editorPane),
                        const SizedBox(width: 10),
                        Expanded(child: previewPane),
                      ],
                    )
                  : editorPane,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _tagsController,
              enabled: canEdit,
              contextMenuBuilder: _buildEditorContextMenu,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: theme.textColor,
                  ),
              decoration: const InputDecoration(
                labelText: 'Tags (comma separated)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: <Widget>[
                _MetaPill(
                  icon: Icons.update_rounded,
                  text:
                      '${isDeleted ? 'Trashed' : 'Updated'} ${_formatDateTime(selected.deletedAt ?? selected.updatedAt)}',
                ),
                _MetaPill(icon: Icons.notes_rounded, text: '$words words'),
                _MetaPill(
                    icon: Icons.text_fields_rounded, text: '$chars chars'),
                _MetaPill(
                  icon: Icons.menu_book_rounded,
                  text: readMinutes == 0
                      ? 'No read time'
                      : '$readMinutes min read',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEditorPane(
    BuildContext context,
    bool canEdit,
    ColorScheme colorScheme,
    _NotesTheme theme,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: _focusMode ? 24 : 12,
        vertical: _focusMode ? 18 : 8,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.panelBorderColor),
        gradient: theme.editorGradient,
      ),
      child: TextField(
        controller: _contentController,
        focusNode: _contentFocusNode,
        enabled: canEdit,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        contextMenuBuilder: _buildEditorContextMenu,
        style: TextStyle(
          fontSize: _editorFontSize,
          height: _editorLineHeight,
          color: theme.editorTextColor,
          fontFamily: 'monospace',
        ),
        decoration: const InputDecoration(
          hintText: 'Write your note...',
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildPreviewPane(
    BuildContext context,
    EditorPreviewMode mode,
    String content,
    _NotesTheme theme,
  ) {
    final normalized = content.trim();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.panelBorderColor),
        gradient: theme.previewGradient,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.visibility_rounded, size: 16, color: theme.iconColor),
              const SizedBox(width: 6),
              Text(
                'Preview: ${mode.name.toUpperCase()}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: theme.textColor,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (mode) {
              EditorPreviewMode.none =>
                const Center(child: Text('Preview disabled')),
              EditorPreviewMode.markdown => Markdown(
                  data: content,
                  selectable: true,
                  shrinkWrap: true,
                ),
              EditorPreviewMode.svg => normalized.startsWith('<svg')
                  ? SvgPicture.string(content)
                  : const Center(
                      child:
                          Text('SVG preview needs content starting with <svg>'),
                    ),
              EditorPreviewMode.html => SingleChildScrollView(
                  child: SelectableText(
                    content,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                    ),
                  ),
                ),
              EditorPreviewMode.code => SingleChildScrollView(
                  child: SelectableText(
                    content,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 13,
                    ),
                  ),
                ),
              EditorPreviewMode.plain => SingleChildScrollView(
                  child: SelectableText(content),
                ),
              EditorPreviewMode.auto => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEditorContextMenu(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    final items = editableTextState.contextMenuButtonItems;
    items.add(
      ContextMenuButtonItem(
        label: 'Bold',
        onPressed: () {
          ContextMenuController.removeAny();
          _toggleBoldShortcut();
        },
      ),
    );
    items.add(
      ContextMenuButtonItem(
        label: 'Code',
        onPressed: () {
          ContextMenuController.removeAny();
          _toggleCodeShortcut();
        },
      ),
    );
    items.add(
      ContextMenuButtonItem(
        label: 'Timestamp',
        onPressed: () {
          ContextMenuController.removeAny();
          _insertAtCursor(
            '\n${DateTime.now().toLocal().toIso8601String().substring(0, 16).replaceFirst('T', ' ')}\n',
          );
        },
      ),
    );
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: items,
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$month/$day ${local.year} $hour:$minute';
  }

  _NotesTheme _notesThemeForPreset(
      NotesThemePreset preset, ThemeData baseTheme) {
    return switch (preset) {
      NotesThemePreset.luminous => const _NotesTheme(
          backgroundGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFFAF8FF),
              Color(0xFFF2F3FF),
              Color(0xFFEAF0FF),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          workspaceGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7F8FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          railGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF2F3FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          toolbarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF4F6FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          tabBarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF4F5FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          explorerGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7F8FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          editorGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFAFBFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          previewGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF9FAFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          listPanelColor: Color(0xFFF8F9FF),
          listSelectedColor: Color(0xFFE7ECFF),
          activeTabColor: Color(0xFFFFFFFF),
          inactiveTabColor: Color(0xFFF2F4FF),
          editorPanelColor: Color(0xFFFFFFFF),
          menuBarColor: Color(0xFFF8F9FF),
          toolbarColor: Color(0xFFF4F6FF),
          searchBarColor: Color(0xFFFFFFFF),
          previewBackgroundColor: Color(0xFFF9FAFF),
          iconColor: Color(0xFF2E5BFF),
          accentColor: Color(0xFF6A5CFF),
          panelBorderColor: Color(0xFFD7DCF0),
          edgeColor: Color(0xFFD7DCF0),
          shadowColor: Color(0xFF8C95C7),
          textColor: Color(0xFF131B2E),
          mutedTextColor: Color(0xFF434656),
          editorTextColor: Color(0xFF131B2E),
        ),
      NotesThemePreset.ocean => const _NotesTheme(
          backgroundGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFF7FAFF),
              Color(0xFFEAF4FF),
              Color(0xFFF9F7FF),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          workspaceGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFFFFFFF),
              Color(0xFFF7FBFF),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          railGradient: LinearGradient(
            colors: <Color>[Color(0xFFFDFEFF), Color(0xFFEAF3FF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          toolbarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF3F7FF)],
          ),
          tabBarGradient: LinearGradient(
            colors: <Color>[Color(0xFFF9FBFF), Color(0xFFF0F5FF)],
          ),
          explorerGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF8FBFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          editorGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF8FBFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          previewGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7FAFF)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          listPanelColor: Color(0xFFF8FBFF),
          listSelectedColor: Color(0xFFD9ECFF),
          activeTabColor: Color(0xFFFFFFFF),
          inactiveTabColor: Color(0xFFF2F6FB),
          editorPanelColor: Color(0xFFFFFFFF),
          menuBarColor: Color(0xFFF8FBFF),
          toolbarColor: Color(0xFFF4F8FF),
          searchBarColor: Color(0xFFFFFFFF),
          previewBackgroundColor: Color(0xFFF7FAFF),
          iconColor: Color(0xFF356BFF),
          accentColor: Color(0xFF7A5CFF),
          panelBorderColor: Color(0xFFD7E2F6),
          edgeColor: Color(0xFFD7E2F6),
          shadowColor: Color(0xFF5173C9),
          textColor: Color(0xFF1F2A44),
          mutedTextColor: Color(0xFF6C7A99),
          editorTextColor: Color(0xFF182033),
        ),
      NotesThemePreset.forest => const _NotesTheme(
          backgroundGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFF7FFF8),
              Color(0xFFEFFAF1),
              Color(0xFFF9F7FF)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          workspaceGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF6FBF7)],
          ),
          railGradient: LinearGradient(
            colors: <Color>[Color(0xFFFDFEFE), Color(0xFFEAF7EE)],
          ),
          toolbarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF1FAF3)],
          ),
          tabBarGradient: LinearGradient(
            colors: <Color>[Color(0xFFF8FCF8), Color(0xFFF1F8F2)],
          ),
          explorerGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF8FCF9)],
          ),
          editorGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF8FCF9)],
          ),
          previewGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7FBF8)],
          ),
          listPanelColor: Color(0xFFF7FBF8),
          listSelectedColor: Color(0xFFDDF3E3),
          activeTabColor: Color(0xFFFFFFFF),
          inactiveTabColor: Color(0xFFF2F7F3),
          editorPanelColor: Color(0xFFFFFFFF),
          menuBarColor: Color(0xFFF7FBF8),
          toolbarColor: Color(0xFFF1F8F3),
          searchBarColor: Color(0xFFFFFFFF),
          previewBackgroundColor: Color(0xFFF7FBF8),
          iconColor: Color(0xFF2E7D57),
          accentColor: Color(0xFF4BC18D),
          panelBorderColor: Color(0xFFD4E7D8),
          edgeColor: Color(0xFFD4E7D8),
          shadowColor: Color(0xFF7CB18E),
          textColor: Color(0xFF163426),
          mutedTextColor: Color(0xFF678376),
          editorTextColor: Color(0xFF143022),
        ),
      NotesThemePreset.sunset => const _NotesTheme(
          backgroundGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFFFF5EC),
              Color(0xFFFFE7DF),
              Color(0xFFF6F0FF)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          workspaceGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFF8F4)],
          ),
          railGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFCFA), Color(0xFFFFE9DD)],
          ),
          toolbarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFF1E9)],
          ),
          tabBarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFBF8), Color(0xFFFFF0E5)],
          ),
          explorerGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFF8F3)],
          ),
          editorGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFF9F6)],
          ),
          previewGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFFFF7F1)],
          ),
          listPanelColor: Color(0xFFFFF8F3),
          listSelectedColor: Color(0xFFFFE2D2),
          activeTabColor: Color(0xFFFFFFFF),
          inactiveTabColor: Color(0xFFFFF5F0),
          editorPanelColor: Color(0xFFFFFFFF),
          menuBarColor: Color(0xFFFFF8F2),
          toolbarColor: Color(0xFFFFF2EA),
          searchBarColor: Color(0xFFFFFFFF),
          previewBackgroundColor: Color(0xFFFFF9F4),
          iconColor: Color(0xFFDB6A32),
          accentColor: Color(0xFFFF7B5C),
          panelBorderColor: Color(0xFFF1D5C8),
          edgeColor: Color(0xFFF1D5C8),
          shadowColor: Color(0xFFFF9D72),
          textColor: Color(0xFF3A241B),
          mutedTextColor: Color(0xFF8A6B5A),
          editorTextColor: Color(0xFF2E1E17),
        ),
      NotesThemePreset.graphite => const _NotesTheme(
          backgroundGradient: LinearGradient(
            colors: <Color>[
              Color(0xFFF7F8FA),
              Color(0xFFEDEFF4),
              Color(0xFFF6F6FF)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          workspaceGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7F8FB)],
          ),
          railGradient: LinearGradient(
            colors: <Color>[Color(0xFFFDFEFF), Color(0xFFEFEFF5)],
          ),
          toolbarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF2F4F8)],
          ),
          tabBarGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF2F4F8)],
          ),
          explorerGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF6F8FC)],
          ),
          editorGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF7F8FB)],
          ),
          previewGradient: LinearGradient(
            colors: <Color>[Color(0xFFFFFFFF), Color(0xFFF5F6FA)],
          ),
          listPanelColor: Color(0xFFF7F8FB),
          listSelectedColor: Color(0xFFE2E6F0),
          activeTabColor: Color(0xFFFFFFFF),
          inactiveTabColor: Color(0xFFF2F4F8),
          editorPanelColor: Color(0xFFFFFFFF),
          menuBarColor: Color(0xFFF7F8FB),
          toolbarColor: Color(0xFFF2F4F8),
          searchBarColor: Color(0xFFFFFFFF),
          previewBackgroundColor: Color(0xFFF8F9FB),
          iconColor: Color(0xFF39424E),
          accentColor: Color(0xFF7C8CFF),
          panelBorderColor: Color(0xFFD8DDE8),
          edgeColor: Color(0xFFD8DDE8),
          shadowColor: Color(0xFF7A86A3),
          textColor: Color(0xFF1E2430),
          mutedTextColor: Color(0xFF677084),
          editorTextColor: Color(0xFF1E2430),
        ),
    };
  }
}

class _NotesTheme {
  const _NotesTheme({
    required this.backgroundGradient,
    required this.workspaceGradient,
    required this.railGradient,
    required this.toolbarGradient,
    required this.tabBarGradient,
    required this.explorerGradient,
    required this.editorGradient,
    required this.previewGradient,
    required this.listPanelColor,
    required this.listSelectedColor,
    required this.activeTabColor,
    required this.inactiveTabColor,
    required this.editorPanelColor,
    required this.menuBarColor,
    required this.toolbarColor,
    required this.searchBarColor,
    required this.previewBackgroundColor,
    required this.iconColor,
    required this.accentColor,
    required this.panelBorderColor,
    required this.edgeColor,
    required this.shadowColor,
    required this.textColor,
    required this.mutedTextColor,
    required this.editorTextColor,
  });

  final Gradient backgroundGradient;
  final Gradient workspaceGradient;
  final Gradient railGradient;
  final Gradient toolbarGradient;
  final Gradient tabBarGradient;
  final Gradient explorerGradient;
  final Gradient editorGradient;
  final Gradient previewGradient;
  final Color listPanelColor;
  final Color listSelectedColor;
  final Color activeTabColor;
  final Color inactiveTabColor;
  final Color editorPanelColor;
  final Color menuBarColor;
  final Color toolbarColor;
  final Color searchBarColor;
  final Color previewBackgroundColor;
  final Color iconColor;
  final Color accentColor;
  final Color panelBorderColor;
  final Color edgeColor;
  final Color shadowColor;
  final Color textColor;
  final Color mutedTextColor;
  final Color editorTextColor;
}


class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: Theme.of(context)
            .colorScheme
            .surfaceContainerHighest
            .withValues(alpha: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14),
          const SizedBox(width: 6),
          Text(text, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}
