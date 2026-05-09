import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/default_command_registry.dart';
import '../../data/system_search_service.dart';
import '../../domain/command_item.dart';

class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.staticCommands,
    required this.registry,
  });

  final List<CommandItem> staticCommands;
  final DefaultCommandRegistry registry;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();

  late List<CommandItem> _filtered;
  List<SystemSearchResult> _sysResults = [];
  bool _sysSearching = false;
  StreamSubscription<List<SystemSearchResult>>? _sysSub;
  int _focusedIndex = 0;

  @override
  void initState() {
    super.initState();
    _filtered =
        widget.registry.build(query: '', staticCommands: widget.staticCommands);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _focusNode.requestFocus());
  }

  @override
  void dispose() {
    _sysSub?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _sysSub?.cancel();
    setState(() {
      _filtered = widget.registry.build(
        query: value,
        staticCommands: widget.staticCommands,
      );
      _sysResults = [];
      _focusedIndex = 0;
    });

    final q = value.trim();
    if (q.isEmpty) return;

    setState(() => _sysSearching = true);
    _sysSub = SystemSearchService.instance.search(q).listen(
      (results) {
        if (mounted) setState(() => _sysResults = results);
      },
      onDone: () {
        if (mounted) setState(() => _sysSearching = false);
      },
      onError: (_) {
        if (mounted) setState(() => _sysSearching = false);
      },
    );
  }

  int get _totalCount => _filtered.length + _sysResults.length;

  void _moveFocus(int delta) {
    if (_totalCount == 0) return;
    setState(() {
      _focusedIndex = (_focusedIndex + delta).clamp(0, _totalCount - 1);
    });
  }

  void _activateFocused() {
    if (_focusedIndex < _filtered.length) {
      Navigator.of(context).pop(_filtered[_focusedIndex]);
    } else {
      final sysIdx = _focusedIndex - _filtered.length;
      if (sysIdx < _sysResults.length) {
        _launchSysResult(_sysResults[sysIdx]);
      }
    }
  }

  Future<void> _launchSysResult(SystemSearchResult result) async {
    Navigator.of(context).pop(); // close palette first
    try {
      await SystemSearchService.instance.launch(result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open "${result.name}"')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          _moveFocus(1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _moveFocus(-1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.enter) {
          _activateFocused();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: isWide ? 120 : 16,
          vertical: isWide ? 80 : 24,
        ),
        child: SizedBox(
          width: isWide ? 860 : double.infinity,
          height: isWide ? 580 : 520,
          child: Column(
            children: [
              // ── Search input ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  onChanged: _onQueryChanged,
                  onSubmitted: (_) => _activateFocused(),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Type a command, app, file, or web search…',
                    suffixIcon: _sysSearching
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const Divider(height: 1),

              // ── Results list ──────────────────────────────────────────────
              Expanded(
                child: _totalCount == 0
                    ? _buildEmpty(cs)
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: _totalCount +
                            (_sysResults.isNotEmpty ? 1 : 0) +
                            (_filtered.isNotEmpty && _sysResults.isNotEmpty
                                ? 1
                                : 0),
                        itemBuilder: (context, index) =>
                            _buildItem(context, index, cs),
                      ),
              ),

              const Divider(height: 1),
              _buildFooter(cs),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItem(BuildContext context, int rawIndex, ColorScheme cs) {
    // Section header for commands
    if (_filtered.isNotEmpty &&
        _sysResults.isNotEmpty &&
        rawIndex == _filtered.length) {
      return _SectionHeader(
        label: 'Apps & Files',
        icon: Icons.folder_open_rounded,
        cs: cs,
        trailing: _sysSearching ? const _SpinnerBadge() : null,
      );
    }

    // Adjust index past the section header
    final adjustedIndex = (_filtered.isNotEmpty &&
            _sysResults.isNotEmpty &&
            rawIndex > _filtered.length)
        ? rawIndex - 1
        : rawIndex;

    if (adjustedIndex < _filtered.length) {
      final item = _filtered[adjustedIndex];
      final isFocused = adjustedIndex == _focusedIndex;
      return _CommandTile(
        item: item,
        isFocused: isFocused,
        onTap: () => Navigator.of(context).pop(item),
        cs: cs,
      );
    }

    final sysIdx = adjustedIndex - _filtered.length;
    if (sysIdx < _sysResults.length) {
      final result = _sysResults[sysIdx];
      final globalIdx = _filtered.length + sysIdx;
      final isFocused = globalIdx == _focusedIndex;
      return _SysResultTile(
        result: result,
        isFocused: isFocused,
        onTap: () => _launchSysResult(result),
        onReveal: result.type != SystemResultType.app
            ? () async {
                Navigator.of(context).pop();
                await SystemSearchService.instance.revealInExplorer(result);
              }
            : null,
        cs: cs,
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildEmpty(ColorScheme cs) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded,
              size: 40, color: cs.onSurfaceVariant.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          Text('No results found',
              style: TextStyle(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildFooter(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _FooterKey(label: '↑↓', hint: 'navigate', cs: cs),
          const SizedBox(width: 16),
          _FooterKey(label: '↵', hint: 'run', cs: cs),
          const SizedBox(width: 16),
          _FooterKey(label: 'Esc', hint: 'close', cs: cs),
          const Spacer(),
          if (_sysResults.isNotEmpty)
            Text(
              '${_sysResults.length} file${_sysResults.length == 1 ? '' : 's'} found',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

// ── Tiles ─────────────────────────────────────────────────────────────────────

class _CommandTile extends StatelessWidget {
  const _CommandTile({
    required this.item,
    required this.isFocused,
    required this.onTap,
    required this.cs,
  });

  final CommandItem item;
  final bool isFocused;
  final VoidCallback onTap;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isFocused ? cs.primary.withValues(alpha: 0.08) : null,
      child: ListTile(
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: cs.surfaceContainerHigh,
          child: Icon(item.icon, size: 16, color: cs.onSurfaceVariant),
        ),
        title: Text(item.title,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isFocused ? cs.primary : null)),
        subtitle: Text(item.subtitle,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        onTap: onTap,
        dense: true,
      ),
    );
  }
}

class _SysResultTile extends StatelessWidget {
  const _SysResultTile({
    required this.result,
    required this.isFocused,
    required this.onTap,
    required this.cs,
    this.onReveal,
  });

  final SystemSearchResult result;
  final bool isFocused;
  final VoidCallback onTap;
  final VoidCallback? onReveal;
  final ColorScheme cs;

  IconData get _icon => switch (result.type) {
        SystemResultType.app => Icons.apps_rounded,
        SystemResultType.folder => Icons.folder_rounded,
        SystemResultType.file => _fileIcon(result.name),
      };

  Color get _iconColor => switch (result.type) {
        SystemResultType.app => const Color(0xFF2563EB),
        SystemResultType.folder => const Color(0xFFD97706),
        SystemResultType.file => const Color(0xFF059669),
      };

  static IconData _fileIcon(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return switch (ext) {
      'pdf' => Icons.picture_as_pdf_rounded,
      'doc' || 'docx' => Icons.description_rounded,
      'xls' || 'xlsx' => Icons.table_chart_rounded,
      'ppt' || 'pptx' => Icons.slideshow_rounded,
      'jpg' || 'jpeg' || 'png' || 'gif' || 'webp' => Icons.image_rounded,
      'mp4' || 'mov' || 'avi' => Icons.video_file_rounded,
      'mp3' || 'wav' || 'flac' => Icons.audio_file_rounded,
      'zip' || 'rar' || '7z' => Icons.folder_zip_rounded,
      'dart' || 'rs' || 'py' || 'js' || 'ts' => Icons.code_rounded,
      _ => Icons.insert_drive_file_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: isFocused ? cs.primary.withValues(alpha: 0.08) : null,
      child: ListTile(
        leading: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(_icon, size: 16, color: _iconColor),
        ),
        title: Text(
          result.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: isFocused ? cs.primary : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          result.displayPath,
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: onReveal != null
            ? IconButton(
                icon: Icon(Icons.folder_open_rounded,
                    size: 16, color: cs.onSurfaceVariant),
                onPressed: onReveal,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              )
            : null,
        onTap: onTap,
        dense: true,
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.label,
    required this.icon,
    required this.cs,
    this.trailing,
  });

  final String label;
  final IconData icon;
  final ColorScheme cs;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Icon(icon, size: 13, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: cs.onSurfaceVariant,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
          const SizedBox(width: 8),
          Expanded(child: Divider(color: cs.outlineVariant, height: 1)),
        ],
      ),
    );
  }
}

// ── Footer key hint ───────────────────────────────────────────────────────────

class _FooterKey extends StatelessWidget {
  const _FooterKey({required this.label, required this.hint, required this.cs});

  final String label;
  final String hint;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface)),
        ),
        const SizedBox(width: 4),
        Text(hint, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
      ],
    );
  }
}

class _SpinnerBadge extends StatelessWidget {
  const _SpinnerBadge();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 12,
      height: 12,
      child: CircularProgressIndicator(strokeWidth: 1.5),
    );
  }
}
