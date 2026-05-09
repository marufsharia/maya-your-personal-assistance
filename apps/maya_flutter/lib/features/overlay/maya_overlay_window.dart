/// R6: Floating Overlay Window
///
/// A draggable, always-on-top-style floating panel that provides quick access
/// to clipboard history, AI input, and navigation shortcuts.
/// Triggered by Ctrl+Space (R5 hotkey) or the floating trigger button.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/native_clipboard_service.dart';
import '../../features/ai/data/ai_inline_service.dart';
import '../../features/ai/presentation/ai_response_dialog.dart';
import 'overlay_window_service.dart';

// ── Public entry-point ────────────────────────────────────────────────────────

/// Wraps [child] with the overlay layer. Place this at the root of the widget
/// tree (inside MaterialApp's builder) so the overlay sits above everything.
class MayaOverlayLayer extends StatefulWidget {
  const MayaOverlayLayer({super.key, required this.child});

  final Widget child;

  @override
  State<MayaOverlayLayer> createState() => _MayaOverlayLayerState();
}

class _MayaOverlayLayerState extends State<MayaOverlayLayer>
    with SingleTickerProviderStateMixin {
  final _service = OverlayWindowService.instance;
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut));

    _service.isVisible.addListener(_onVisibilityChanged);
  }

  void _onVisibilityChanged() {
    if (_service.isVisible.value) {
      _animCtrl.forward();
    } else {
      _animCtrl.reverse();
    }
  }

  @override
  void dispose() {
    _service.isVisible.removeListener(_onVisibilityChanged);
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,

        // Scrim — dismiss on tap outside
        ValueListenableBuilder<bool>(
          valueListenable: _service.isVisible,
          builder: (context, visible, _) {
            if (!visible && !_animCtrl.isAnimating) {
              return const SizedBox.shrink();
            }
            return FadeTransition(
              opacity: _fadeAnim,
              child: GestureDetector(
                onTap: _service.hide,
                behavior: HitTestBehavior.translucent,
                child: Container(color: Colors.black.withValues(alpha: 0.28)),
              ),
            );
          },
        ),

        // The overlay panel itself
        ValueListenableBuilder<bool>(
          valueListenable: _service.isVisible,
          builder: (context, visible, _) {
            if (!visible && !_animCtrl.isAnimating) {
              return const SizedBox.shrink();
            }
            return FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: const _DraggableOverlayPanel(),
              ),
            );
          },
        ),

        // Always-visible floating trigger button
        const _FloatingTriggerButton(),
      ],
    );
  }
}

// ── Draggable panel ───────────────────────────────────────────────────────────

class _DraggableOverlayPanel extends StatefulWidget {
  const _DraggableOverlayPanel();

  @override
  State<_DraggableOverlayPanel> createState() => _DraggableOverlayPanelState();
}

class _DraggableOverlayPanelState extends State<_DraggableOverlayPanel> {
  // Default position: centred horizontally, near top
  Offset _position = const Offset(0, 0);
  bool _positioned = false;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    // Set initial position once we know screen size
    if (!_positioned) {
      _position = Offset((size.width - _kPanelWidth) / 2, 80);
      _positioned = true;
    }

    return Positioned(
      left: _position.dx
          .clamp(0, (size.width - _kPanelWidth).clamp(0, double.infinity)),
      top: _position.dy
          .clamp(0, (size.height - _kPanelMinHeight).clamp(0, double.infinity)),
      child: GestureDetector(
        onPanUpdate: (details) {
          setState(() {
            _position = Offset(
              (_position.dx + details.delta.dx)
                  .clamp(0, size.width - _kPanelWidth),
              (_position.dy + details.delta.dy)
                  .clamp(0, size.height - _kPanelMinHeight),
            );
          });
        },
        child: const _OverlayPanelContent(),
      ),
    );
  }
}

const double _kPanelWidth = 420;
const double _kPanelMinHeight = 120.0;

// ── Panel content ─────────────────────────────────────────────────────────────

class _OverlayPanelContent extends StatefulWidget {
  const _OverlayPanelContent();

  @override
  State<_OverlayPanelContent> createState() => _OverlayPanelContentState();
}

class _OverlayPanelContentState extends State<_OverlayPanelContent> {
  final _service = OverlayWindowService.instance;
  final _inputController = TextEditingController();
  final _inputFocus = FocusNode();
  List<ClipboardEntryNative> _recentItems = [];
  StreamSubscription<ClipboardEntryNative>? _clipSub;

  @override
  void initState() {
    super.initState();
    _loadRecent();
    _clipSub = NativeClipboardService().onClipboardChange.listen((_) {
      if (mounted) _loadRecent();
    });
    // Auto-focus the input when the overlay opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _inputFocus.requestFocus();
    });
  }

  void _loadRecent() {
    try {
      final items = NativeClipboardService().getRecentItems(limit: 5);
      if (mounted) setState(() => _recentItems = items);
    } catch (_) {}
  }

  @override
  void dispose() {
    _clipSub?.cancel();
    _inputController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      elevation: 24,
      borderRadius: BorderRadius.circular(20),
      color: Colors.transparent,
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape) {
            _service.hide();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Container(
          width: _kPanelWidth,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF111827).withValues(alpha: 0.97)
                : colorScheme.surfaceContainerLowest.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.18),
                blurRadius: 40,
                spreadRadius: 2,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: _kPanelWidth,
              maxHeight: 520,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTitleBar(colorScheme),
                _buildSearchInput(colorScheme),
                _buildQuickActions(colorScheme),
                if (_recentItems.isNotEmpty) ...[
                  _buildDivider(colorScheme),
                  Flexible(child: _buildRecentClipboard(colorScheme)),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitleBar(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.primary, cs.primaryContainer],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                Icon(Icons.auto_awesome_rounded, color: cs.onPrimary, size: 16),
          ),
          const SizedBox(width: 10),
          Text(
            'Maya',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'Ctrl+Space',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: cs.primary,
              ),
            ),
          ),
          const Spacer(),
          // Drag hint
          Icon(Icons.drag_indicator_rounded,
              size: 18, color: cs.onSurfaceVariant.withValues(alpha: 0.5)),
          const SizedBox(width: 4),
          InkWell(
            onTap: _service.hide,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(Icons.close_rounded,
                  size: 18, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchInput(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: TextField(
        controller: _inputController,
        focusNode: _inputFocus,
        decoration: InputDecoration(
          hintText: 'Ask Maya anything...',
          prefixIcon:
              Icon(Icons.search_rounded, size: 20, color: cs.onSurfaceVariant),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _inputController,
            builder: (_, val, __) => val.text.isEmpty
                ? const SizedBox.shrink()
                : InkWell(
                    onTap: _submitQuery,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child:
                          Icon(Icons.send_rounded, size: 18, color: cs.primary),
                    ),
                  ),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cs.primary, width: 1.5),
          ),
          filled: true,
          fillColor: cs.surfaceContainerLow.withValues(alpha: 0.6),
        ),
        onSubmitted: (_) => _submitQuery(),
        textInputAction: TextInputAction.send,
      ),
    );
  }

  Future<void> _submitQuery() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    final stream = AiInlineService.instance.ask(text);
    _inputController.clear();

    if (!mounted) {
      return;
    }

    await AiResponseDialog.show(
      context,
      title: 'Ask Maya',
      stream: stream,
    );
  }

  Widget _buildQuickActions(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: [
          _QuickActionChip(
            icon: Icons.content_paste_rounded,
            label: 'Clipboard',
            color: cs.primary,
            onTap: () => _service.hide(),
          ),
          const SizedBox(width: 8),
          _QuickActionChip(
            icon: Icons.auto_awesome_rounded,
            label: 'AI',
            color: const Color(0xFF7C3AED),
            onTap: () => _service.hide(),
          ),
          const SizedBox(width: 8),
          _QuickActionChip(
            icon: Icons.keyboard_voice_rounded,
            label: 'Voice',
            color: const Color(0xFF059669),
            onTap: () => _service.hide(),
          ),
          const SizedBox(width: 8),
          _QuickActionChip(
            icon: Icons.translate_rounded,
            label: 'Translate',
            color: const Color(0xFFD97706),
            onTap: () => _service.hide(),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: [
          Text(
            'Recent clipboard',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: cs.onSurfaceVariant,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: cs.outlineVariant, height: 1)),
        ],
      ),
    );
  }

  Widget _buildRecentClipboard(ColorScheme cs) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      shrinkWrap: true,
      physics: const ClampingScrollPhysics(),
      itemCount: _recentItems.length,
      itemBuilder: (_, i) => _ClipboardItemTile(item: _recentItems[i], cs: cs),
    );
  }
}

// ── Quick action chip ─────────────────────────────────────────────────────────

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Clipboard item tile ───────────────────────────────────────────────────────

class _ClipboardItemTile extends StatelessWidget {
  const _ClipboardItemTile({required this.item, required this.cs});

  final ClipboardEntryNative item;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final typeIcon = switch (item.format) {
      'url' => Icons.link_rounded,
      'email' => Icons.email_rounded,
      'code' => Icons.code_rounded,
      'phone' => Icons.phone_rounded,
      _ => Icons.text_fields_rounded,
    };

    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: item.content));
        OverlayWindowService.instance.hide();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied to clipboard'),
            duration: Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: Row(
          children: [
            Icon(typeIcon, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.content,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (item.isSensitive)
              Icon(Icons.lock_outline_rounded,
                  size: 12, color: cs.error.withValues(alpha: 0.7)),
            Icon(Icons.content_copy_rounded,
                size: 12, color: cs.onSurfaceVariant.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

// ── Floating trigger button ───────────────────────────────────────────────────

class _FloatingTriggerButton extends StatelessWidget {
  const _FloatingTriggerButton();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Positioned(
      right: 20,
      bottom: 20,
      child: ValueListenableBuilder<bool>(
        valueListenable: OverlayWindowService.instance.isVisible,
        builder: (context, visible, _) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              gradient: visible
                  ? null
                  : LinearGradient(
                      colors: [cs.primary, cs.primaryContainer],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              color: visible ? cs.surfaceContainerHigh : null,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: visible
                    ? cs.outlineVariant
                    : cs.primary.withValues(alpha: 0.3),
              ),
              boxShadow: visible
                  ? []
                  : [
                      BoxShadow(
                        color: cs.primary.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: OverlayWindowService.instance.toggle,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        visible
                            ? Icons.close_rounded
                            : Icons.auto_awesome_rounded,
                        size: 18,
                        color: visible ? cs.onSurfaceVariant : cs.onPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        visible ? 'Close' : 'Maya',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: visible ? cs.onSurfaceVariant : cs.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
