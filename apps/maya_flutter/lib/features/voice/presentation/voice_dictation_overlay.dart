/// Voice Dictation Overlay — Phase V4
///
/// A small always-on-top floating panel that sits above all other windows.
/// Triggered by Ctrl+Shift+R (voice_input hotkey from R5).
/// Speak → text is injected into the active app via Rust SendInput.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/voice_dictation_service.dart';
import '../../../core/services/native_clipboard_service.dart';

// ── Overlay service ───────────────────────────────────────────────────────────

class VoiceOverlayService {
  VoiceOverlayService._();
  static final VoiceOverlayService instance = VoiceOverlayService._();

  final ValueNotifier<bool> isVisible = ValueNotifier(false);
  StreamSubscription<String>? _hotkeySubscription;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    _hotkeySubscription = GlobalHotkeyService().onHotkey.listen(_onHotkey);
  }

  void _onHotkey(String action) {
    if (action == 'voice_input') toggle();
  }

  void show() => isVisible.value = true;
  void hide() => isVisible.value = false;
  void toggle() => isVisible.value = !isVisible.value;

  void dispose() {
    _hotkeySubscription?.cancel();
    isVisible.dispose();
  }
}

// ── Overlay layer widget ──────────────────────────────────────────────────────

/// Wrap this around your app root (alongside MayaOverlayLayer) to enable
/// the voice dictation overlay.
class VoiceDictationOverlayLayer extends StatelessWidget {
  const VoiceDictationOverlayLayer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        const _VoiceOverlayPanel(),
      ],
    );
  }
}

// ── Draggable panel ───────────────────────────────────────────────────────────

class _VoiceOverlayPanel extends StatefulWidget {
  const _VoiceOverlayPanel();

  @override
  State<_VoiceOverlayPanel> createState() => _VoiceOverlayPanelState();
}

class _VoiceOverlayPanelState extends State<_VoiceOverlayPanel>
    with SingleTickerProviderStateMixin {
  final _overlayService = VoiceOverlayService.instance;
  late final AnimationController _animCtrl;
  late final Animation<double> _scaleAnim;
  Offset _position = const Offset(0, 0);
  bool _positioned = false;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _scaleAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack);
    _overlayService.isVisible.addListener(_onVisibilityChanged);
  }

  void _onVisibilityChanged() {
    if (_overlayService.isVisible.value) {
      _animCtrl.forward();
    } else {
      _animCtrl.reverse();
    }
  }

  @override
  void dispose() {
    _overlayService.isVisible.removeListener(_onVisibilityChanged);
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (!_positioned) {
      // Default: bottom-left, above the Maya trigger button
      _position = Offset(20, size.height - 280);
      _positioned = true;
    }

    return ValueListenableBuilder<bool>(
      valueListenable: _overlayService.isVisible,
      builder: (context, visible, _) {
        if (!visible && !_animCtrl.isAnimating) {
          return const SizedBox.shrink();
        }
        return Positioned(
          left: _position.dx.clamp(0, size.width - _kOverlayWidth),
          top: _position.dy.clamp(0, size.height - _kOverlayHeight),
          child: GestureDetector(
            onPanUpdate: (d) => setState(() {
              _position = Offset(
                (_position.dx + d.delta.dx)
                    .clamp(0, size.width - _kOverlayWidth),
                (_position.dy + d.delta.dy)
                    .clamp(0, size.height - _kOverlayHeight),
              );
            }),
            child: ScaleTransition(
              scale: _scaleAnim,
              alignment: Alignment.bottomLeft,
              child: const _VoiceOverlayContent(),
            ),
          ),
        );
      },
    );
  }
}

const double _kOverlayWidth = 320;
const double _kOverlayHeight = 220;

// ── Overlay content ───────────────────────────────────────────────────────────

class _VoiceOverlayContent extends StatefulWidget {
  const _VoiceOverlayContent();

  @override
  State<_VoiceOverlayContent> createState() => _VoiceOverlayContentState();
}

class _VoiceOverlayContentState extends State<_VoiceOverlayContent> {
  final _service = VoiceDictationService();
  final _overlayService = VoiceOverlayService.instance;
  StreamSubscription<DictationResult>? _resultSub;
  String _displayText = '';
  String _targetWindow = '';
  bool _injecting = false;

  @override
  void initState() {
    super.initState();
    _service.initialize();
    _resultSub = _service.onResult.listen(_onResult);
    _refreshTargetWindow();
  }

  void _refreshTargetWindow() {
    final title = _service.getFocusedWindowTitle();
    if (title.isNotEmpty && mounted) {
      setState(() => _targetWindow = title);
    }
  }

  void _onResult(DictationResult result) {
    if (!mounted) return;
    setState(() => _displayText = result.text);

    if (result.isFinal && result.text.isNotEmpty) {
      _injectText(result.text);
    }
  }

  Future<void> _injectText(String text) async {
    setState(() => _injecting = true);
    final ok = await _service.pasteToActiveApp(text);
    if (mounted) {
      setState(() {
        _injecting = false;
        if (!ok) _displayText = '⚠ Injection failed — text copied to clipboard';
      });
    }
  }

  Future<void> _toggleListening() async {
    if (_service.isListening) {
      await _service.stopListening();
    } else {
      _refreshTargetWindow();
      setState(() => _displayText = '');
      await _service.startListening();
    }
  }

  @override
  void dispose() {
    _resultSub?.cancel();
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final listening = _service.isListening;
        final level = _service.soundLevel;

        return Material(
          elevation: 20,
          borderRadius: BorderRadius.circular(18),
          color: Colors.transparent,
          child: Focus(
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                _overlayService.hide();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Container(
              width: _kOverlayWidth,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.96)
                    : Colors.white.withValues(alpha: 0.97),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: listening
                      ? const Color(0xFF059669).withValues(alpha: 0.6)
                      : cs.outlineVariant.withValues(alpha: 0.5),
                  width: listening ? 1.5 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
                    blurRadius: 32,
                    offset: const Offset(0, 8),
                  ),
                  if (listening)
                    BoxShadow(
                      color: const Color(0xFF059669).withValues(alpha: 0.2),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(cs, listening),
                  _buildTranscriptArea(cs, listening),
                  _buildSoundBar(cs, listening, level),
                  _buildControls(cs, listening),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ColorScheme cs, bool listening) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 0),
      child: Row(
        children: [
          // Animated mic icon
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color:
                  listening ? const Color(0xFF059669) : cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              listening ? Icons.mic_rounded : Icons.mic_none_rounded,
              size: 16,
              color: listening ? Colors.white : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  listening ? 'Listening…' : 'Voice Dictation',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: listening ? const Color(0xFF059669) : cs.onSurface,
                  ),
                ),
                if (_targetWindow.isNotEmpty)
                  Text(
                    '→ $_targetWindow',
                    style: TextStyle(
                      fontSize: 10,
                      color: cs.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          // Drag hint
          Icon(Icons.drag_indicator_rounded,
              size: 16, color: cs.onSurfaceVariant.withValues(alpha: 0.4)),
          const SizedBox(width: 2),
          InkWell(
            onTap: _overlayService.hide,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.close_rounded,
                  size: 16, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptArea(ColorScheme cs, bool listening) {
    final text = _displayText.isNotEmpty
        ? _displayText
        : (listening ? 'Speak now…' : 'Press mic to start');
    final isEmpty = _displayText.isEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.all(10),
      constraints: const BoxConstraints(minHeight: 60, maxHeight: 80),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isEmpty ? cs.onSurfaceVariant : cs.onSurface,
                fontStyle: isEmpty ? FontStyle.italic : FontStyle.normal,
                height: 1.4,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_injecting)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: cs.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSoundBar(ColorScheme cs, bool listening, double level) {
    if (!listening) return const SizedBox(height: 6);
    // Normalize level: speech_to_text returns roughly -160 to 0 dB
    final normalized = ((level + 40) / 40).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: normalized,
          minHeight: 3,
          backgroundColor: cs.outlineVariant.withValues(alpha: 0.3),
          valueColor: AlwaysStoppedAnimation(
            listening ? const Color(0xFF059669) : cs.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildControls(ColorScheme cs, bool listening) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Row(
        children: [
          // Language selector
          Expanded(
            child: _LanguageDropdown(service: _service),
          ),
          const SizedBox(width: 8),
          // Smart punctuation toggle
          InkWell(
            onTap: () {
              _service.smartPunctuation = !_service.smartPunctuation;
              _service.refresh();
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: _service.smartPunctuation
                    ? cs.primary.withValues(alpha: 0.1)
                    : cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _service.smartPunctuation
                      ? cs.primary.withValues(alpha: 0.3)
                      : cs.outlineVariant,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_fix_high_rounded,
                      size: 13,
                      color: _service.smartPunctuation
                          ? cs.primary
                          : cs.onSurfaceVariant),
                  const SizedBox(width: 3),
                  Text(
                    'Auto',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _service.smartPunctuation
                          ? cs.primary
                          : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Main mic button
          GestureDetector(
            onTap: _toggleListening,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: listening
                    ? null
                    : LinearGradient(
                        colors: [cs.primary, cs.primaryContainer],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                color: listening ? const Color(0xFF059669) : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: (listening ? const Color(0xFF059669) : cs.primary)
                        .withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                listening ? Icons.stop_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Language dropdown ─────────────────────────────────────────────────────────

class _LanguageDropdown extends StatelessWidget {
  const _LanguageDropdown({required this.service});
  final VoiceDictationService service;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final langs = service.languages;
    final selected = service.selectedLanguage;

    if (langs.isEmpty) {
      return Text('Loading…',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant));
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<VoiceLanguage>(
          value: selected,
          isDense: true,
          isExpanded: true,
          style: TextStyle(fontSize: 11, color: cs.onSurface),
          items: langs
              .map((l) => DropdownMenuItem(
                    value: l,
                    child: Text(l.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11)),
                  ))
              .toList(),
          onChanged: (l) {
            if (l != null) service.setLanguage(l);
          },
        ),
      ),
    );
  }
}

// ── Punctuation panel ─────────────────────────────────────────────────────────

/// Standalone punctuation insertion panel — can be embedded in VoicePage.
class PunctuationPanel extends StatelessWidget {
  const PunctuationPanel({super.key, required this.onInsert});

  final ValueChanged<String> onInsert;

  static const _punctuation = [
    (',', 'Comma'),
    ('.', 'Period'),
    ('?', 'Question'),
    ('!', 'Exclaim'),
    (':', 'Colon'),
    (';', 'Semicolon'),
    ('—', 'Dash'),
    ('\n', 'New line'),
    ('"', 'Quote'),
    ('(', 'Open ('),
    (')', 'Close )'),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: _punctuation.map((p) {
        return InkWell(
          onTap: () => onInsert(p.$1),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  p.$1 == '\n' ? '↵' : p.$1,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
                ),
                Text(
                  p.$2,
                  style: TextStyle(
                    fontSize: 9,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
