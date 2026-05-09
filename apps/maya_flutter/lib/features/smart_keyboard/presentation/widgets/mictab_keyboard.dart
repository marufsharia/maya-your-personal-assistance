import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ── Palette ───────────────────────────────────────────────────────────────────
const _kBg = Color(0xFF120808);
const _kKeyBg = Color(0xFF1E0E0E);
const _kKeyBorder = Color(0xFF8B1A1A);
const _kKeyBorderBright = Color(0xFFE53935);
const _kText = Color(0xFFEEEEEE);
const _kTextDim = Color(0xFF999999);
const _kAccentTeal = Color(0xFF00BFA5);
const _kAccentGold = Color(0xFFFFB300);
const _kAccentPink = Color(0xFFE91E8C);
const _kShortcutBg = Color(0xFF0D2B28);
const _kShortcutBorder = Color(0xFF00BFA5);
const _kEnterBg = Color(0xFF3B0A0A);
const _kEnterBorder = Color(0xFFE53935);
const _kShiftBg = Color(0xFF2A1A00);
const _kShiftBorder = Color(0xFFFFB300);

// ── Key data ──────────────────────────────────────────────────────────────────
class _Key {
  final String label;
  final String? sub; // secondary label (top-left small)
  final _KeyKind kind;
  final double flex;
  const _Key(this.label, {this.sub, this.kind = _KeyKind.char, this.flex = 1});
}

enum _KeyKind {
  char,
  action,
  shift,
  enter,
  space,
  ctrl,
  alt,
  emoji,
  arrow,
  backspace,
  tab,
  shortcut
}

// ── Rows ──────────────────────────────────────────────────────────────────────
const _symbolsRow = [
  _Key('.'),
  _Key('?'),
  _Key('!'),
  _Key(','),
  _Key('"'),
  _Key(';'),
  _Key(':'),
  _Key('⌫', kind: _KeyKind.backspace, flex: 1.6),
];

const _symbolsRow2 = [
  _Key('⇅', kind: _KeyKind.shift, flex: 1.2),
  _Key('—'),
  _Key('_'),
  _Key('('),
  _Key(')'),
  _Key('-'),
  _Key("'"),
  _Key('↵', kind: _KeyKind.enter, flex: 1.6),
  _Key('⌨', kind: _KeyKind.action, flex: 1.6),
];

const _row0 = [
  _Key('`', sub: '~'),
  _Key('1', sub: '!'),
  _Key('2', sub: '@'),
  _Key('3', sub: '#'),
  _Key('4', sub: r'$'),
  _Key('5', sub: '%'),
  _Key('6', sub: '^'),
  _Key('7', sub: '&'),
  _Key('8', sub: '*'),
  _Key('9', sub: '('),
  _Key('0', sub: ')'),
  _Key('-', sub: '_'),
  _Key('=', sub: '+'),
  _Key('⌫', kind: _KeyKind.backspace, flex: 1.6),
];

const _row1 = [
  _Key('Tab', kind: _KeyKind.tab, flex: 1.4),
  _Key('q'),
  _Key('w'),
  _Key('e'),
  _Key('r'),
  _Key('t'),
  _Key('y'),
  _Key('u'),
  _Key('i'),
  _Key('o'),
  _Key('p'),
  _Key('[', sub: '{'),
  _Key(']', sub: '}'),
  _Key('\\', sub: '|'),
];

const _row2 = [
  _Key('a'),
  _Key('s'),
  _Key('d'),
  _Key('f'),
  _Key('g'),
  _Key('h'),
  _Key('j'),
  _Key('k'),
  _Key('l'),
  _Key(';', sub: ':'),
  _Key("'", sub: '"'),
  _Key('↵', kind: _KeyKind.enter, flex: 1.8),
];

const _row3 = [
  _Key('⇧', kind: _KeyKind.shift, flex: 1.4),
  _Key('z'),
  _Key('x'),
  _Key('c'),
  _Key('v'),
  _Key('b'),
  _Key('n'),
  _Key('m'),
  _Key(',', sub: '<'),
  _Key('.', sub: '>'),
  _Key('/', sub: '?'),
  _Key('⇧', kind: _KeyKind.shift, flex: 1.4),
];

const _row4 = [
  _Key('Ctrl', kind: _KeyKind.ctrl, flex: 1.3),
  _Key('Alt', kind: _KeyKind.alt, flex: 1.1),
  _Key('Space', kind: _KeyKind.space, flex: 5.0),
  _Key('😊', kind: _KeyKind.emoji),
  _Key('←', kind: _KeyKind.arrow),
  _Key('↑', kind: _KeyKind.arrow),
  _Key('↓', kind: _KeyKind.arrow),
  _Key('→', kind: _KeyKind.arrow),
];

// ── Shortcut data ─────────────────────────────────────────────────────────────
class _Shortcut {
  final String keys;
  final String label;
  const _Shortcut(this.keys, this.label);
}

const _shortcuts = [
  _Shortcut('CtrlA', 'Select All'),
  _Shortcut('CtrlC', 'Copy'),
  _Shortcut('CtrlX', 'Cut'),
  _Shortcut('CtrlV', 'Paste'),
  _Shortcut('CtrlZ', 'Undo'),
];

// ── Main widget ───────────────────────────────────────────────────────────────
typedef TextInputCallback = FutureOr<void> Function(String text, {int delayMs});

class MicTabKeyboard extends ConsumerStatefulWidget {
  final TextInputCallback onTextInput;
  final VoidCallback? onVoiceToggle;
  final bool isListening;
  final String language;
  final int repeatInitialDelayMs;
  final int repeatIntervalMs;

  const MicTabKeyboard({
    super.key,
    required this.onTextInput,
    this.onVoiceToggle,
    this.isListening = false,
    this.language = 'English (US)',
    this.repeatInitialDelayMs = 400,
    this.repeatIntervalMs = 80,
  });

  @override
  ConsumerState<MicTabKeyboard> createState() => _MicTabKeyboardState();
}

class _MicTabKeyboardState extends ConsumerState<MicTabKeyboard>
    with TickerProviderStateMixin {
  bool _shift = false;
  bool _caps = false;
  bool _ctrl = false;
  bool _alt = false;
  bool _showSymbols = false;

  late AnimationController _waveCtrl;
  late AnimationController _listenPulse;
  final List<double> _waveSamples = List.generate(60, (i) => 0.0);
  int _waveOffset = 0;
  // Repeat / press state
  int? _pressedKeyId;
  int? _repeatKeyId;
  Timer? _repeatTimer;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    )
      ..addListener(_tickWave)
      ..repeat();

    _listenPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  void _tickWave() {
    if (!widget.isListening) return;
    setState(() {
      final r = math.Random();
      _waveSamples[_waveOffset % _waveSamples.length] =
          (r.nextDouble() * 2 - 1) * 0.6;
      _waveOffset++;
    });
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    _listenPulse.dispose();
    _repeatTimer?.cancel();
    super.dispose();
  }

  // ── Key press ───────────────────────────────────────────────────────────────
  void _onKey(_Key key) {
    switch (key.kind) {
      case _KeyKind.shift:
        setState(() {
          if (_shift && !_caps) {
            _caps = true;
          } else if (_caps) {
            _caps = false;
            _shift = false;
          } else {
            _shift = true;
          }
        });
        return;
      case _KeyKind.ctrl:
        setState(() => _ctrl = !_ctrl);
        return;
      case _KeyKind.alt:
        setState(() => _alt = !_alt);
        return;
      case _KeyKind.backspace:
        widget.onTextInput('\b');
        return;
      case _KeyKind.enter:
        widget.onTextInput('\n');
        _resetOneShot();
        return;
      case _KeyKind.tab:
        widget.onTextInput('\t');
        _resetOneShot();
        return;
      case _KeyKind.space:
        widget.onTextInput(' ');
        _resetOneShot();
        return;
      case _KeyKind.emoji:
        // open emoji picker — placeholder
        return;
      case _KeyKind.arrow:
        widget.onTextInput(key.label);
        return;
      case _KeyKind.action:
        setState(() => _showSymbols = !_showSymbols);
        return;
      case _KeyKind.shortcut:
        return;
      case _KeyKind.char:
        String ch = key.label;
        if (_shift || _caps) ch = ch.toUpperCase();
        if (_ctrl) {
          widget.onTextInput('\x00ctrl+$ch');
        } else {
          widget.onTextInput(ch);
        }
        _resetOneShot();
        return;
    }
  }

  void _onShortcut(_Shortcut s) {
    widget.onTextInput('\x00${s.keys.toLowerCase()}');
  }

  void _resetOneShot() {
    if (_shift && !_caps) setState(() => _shift = false);
    if (_ctrl) setState(() => _ctrl = false);
    if (_alt) setState(() => _alt = false);
  }

  // ── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Container(
      color: _kBg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(),
          _buildWaveform(),
          const SizedBox(height: 6),
          if (_showSymbols) ...[
            _buildRow(_symbolsRow),
            const SizedBox(height: 3),
            _buildRow(_symbolsRow2),
          ] else ...[
            _buildShortcutsSection(),
            const SizedBox(height: 4),
            _buildRow(_row0),
            const SizedBox(height: 3),
            _buildRow(_row1),
            const SizedBox(height: 3),
            _buildRow(_row2),
            const SizedBox(height: 3),
            _buildRow(_row3),
            const SizedBox(height: 3),
            _buildRow(_row4),
          ],
          const SizedBox(height: 6),
          _buildFooter(),
        ],
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: const Color(0xFF0D0505),
      child: Row(
        children: [
          // Red/orange dots
          _dot(const Color(0xFFE53935)),
          const SizedBox(width: 6),
          _dot(const Color(0xFFFF7043)),
          const SizedBox(width: 10),
          // AI label
          const Text('AI',
              style: TextStyle(
                  color: _kAccentPink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13)),
          const SizedBox(width: 4),
          const Icon(Icons.auto_awesome, color: _kAccentPink, size: 13),
          const SizedBox(width: 6),
          // Listening status
          AnimatedBuilder(
            animation: _listenPulse,
            builder: (_, __) => Text(
              widget.isListening ? 'Listening...' : 'Ready',
              style: TextStyle(
                color: widget.isListening
                    ? Color.lerp(
                        _kAccentPink, Colors.white, _listenPulse.value * 0.4)!
                    : _kTextDim,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const Spacer(),
          // Toolbar icons
          _headerIcon(Icons.push_pin_outlined),
          _headerIcon(Icons.language),
          _headerIcon(Icons.translate),
          _headerIcon(Icons.content_paste_outlined),
          _headerIcon(Icons.radio_button_checked_outlined),
          _headerIcon(Icons.settings_outlined),
          const SizedBox(width: 8),
          // Language chip
          GestureDetector(
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF1A0A0A),
                border: Border.all(color: _kKeyBorder),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🇺🇸', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 4),
                  Text(widget.language,
                      style: const TextStyle(color: _kText, fontSize: 11)),
                  const Icon(Icons.arrow_drop_down, color: _kTextDim, size: 14),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  Widget _headerIcon(IconData icon) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Icon(icon, color: _kTextDim, size: 16),
      );

  // ── Waveform ─────────────────────────────────────────────────────────────────
  Widget _buildWaveform() {
    return SizedBox(
      height: 48,
      child: CustomPaint(
        painter: _WavePainter(
          samples: _waveSamples,
          offset: _waveOffset,
          color: widget.isListening ? _kAccentPink : _kKeyBorder,
          active: widget.isListening,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }

  // ── Shortcuts section ────────────────────────────────────────────────────────
  Widget _buildShortcutsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Center(
              child: Text(
                'SHORTCUTS',
                style: TextStyle(
                  color: _kTextDim,
                  fontSize: 9,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Row(
            children: _shortcuts
                .map((s) => Expanded(child: _buildShortcutKey(s)))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcutKey(_Shortcut s) {
    return GestureDetector(
      onTap: () => _onShortcut(s),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: _kShortcutBg,
          border: Border.all(color: _kShortcutBorder, width: 1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.keys,
                style: const TextStyle(
                    color: _kAccentTeal,
                    fontSize: 11,
                    fontWeight: FontWeight.w700)),
            Text(s.label,
                style: const TextStyle(color: _kAccentTeal, fontSize: 9)),
          ],
        ),
      ),
    );
  }

  // ── Key row ──────────────────────────────────────────────────────────────────
  Widget _buildRow(List<_Key> keys) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: keys.asMap().entries.map((entry) {
          final idx = entry.key;
          final k = entry.value;
          final id = k.label.hashCode ^ idx;
          return Expanded(flex: (k.flex * 10).round(), child: _buildKey(k, id));
        }).toList(),
      ),
    );
  }

  Widget _buildKey(_Key key, int id) {
    final isModActive = (key.kind == _KeyKind.shift && (_shift || _caps)) ||
        (key.kind == _KeyKind.ctrl && _ctrl) ||
        (key.kind == _KeyKind.alt && _alt);

    Color bg = _kKeyBg;
    Color border = _kKeyBorder;
    Color textColor = _kText;

    switch (key.kind) {
      case _KeyKind.enter:
        bg = _kEnterBg;
        border = _kEnterBorder;
        break;
      case _KeyKind.shift:
        bg = isModActive ? _kShiftBorder.withValues(alpha: 0.25) : _kShiftBg;
        border = _kShiftBorder;
        textColor = _kAccentGold;
        break;
      case _KeyKind.ctrl:
      case _KeyKind.alt:
        bg = isModActive ? _kKeyBorderBright.withValues(alpha: 0.2) : _kKeyBg;
        border = isModActive ? _kKeyBorderBright : _kKeyBorder;
        break;
      case _KeyKind.space:
        bg = const Color(0xFF160C0C);
        break;
      case _KeyKind.action:
        bg = _kEnterBg;
        border = _kEnterBorder;
        break;
      default:
        break;
    }

    Widget child;
    if (key.kind == _KeyKind.backspace) {
      child = const Icon(Icons.backspace_outlined, color: _kText, size: 15);
    } else if (key.kind == _KeyKind.enter && key.label == '↵') {
      child = const Icon(Icons.keyboard_return, color: _kText, size: 15);
    } else if (key.kind == _KeyKind.action && key.label == '⌨') {
      child = const Icon(Icons.keyboard_alt_outlined,
          color: _kAccentPink, size: 15);
    } else if (key.sub != null) {
      child = Stack(
        children: [
          Positioned(
            top: 2,
            left: 3,
            child: Text(key.sub!,
                style: const TextStyle(color: _kTextDim, fontSize: 8)),
          ),
          Center(
            child: Text(
              (_shift || _caps) && key.kind == _KeyKind.char
                  ? key.label.toUpperCase()
                  : key.label,
              style: TextStyle(
                  color: textColor, fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      );
    } else {
      child = Center(
        child: Text(
          (_shift || _caps) && key.kind == _KeyKind.char
              ? key.label.toUpperCase()
              : key.label,
          style: TextStyle(
            color: textColor,
            fontSize: key.kind == _KeyKind.space ? 11 : 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    final isPressed = _pressedKeyId == id;
    return Semantics(
      label: 'Key ${key.label}',
      button: true,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTapDown: (_) {
            setState(() => _pressedKeyId = id);
            // fire immediate
            _onKey(key);
            // start repeat for supported kinds
            if (key.kind == _KeyKind.char ||
                key.kind == _KeyKind.backspace ||
                key.kind == _KeyKind.space) {
              _startRepeat(id, key);
            }
          },
          onTapUp: (_) => _endPress(id),
          onTapCancel: () => _endPress(id),
          child: AnimatedScale(
            scale: isPressed ? 0.96 : 1.0,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: Container(
              height: 48,
              margin: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: bg,
                border: Border.all(color: border, width: 1),
                borderRadius: BorderRadius.circular(7),
                boxShadow: [
                  BoxShadow(
                    color: border.withValues(alpha: 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Tooltip(message: key.sub ?? key.label, child: child),
            ),
          ),
        ),
      ),
    );
  }

  void _startRepeat(int id, _Key key) {
    _repeatKeyId = id;
    _repeatTimer?.cancel();
    _repeatTimer =
        Timer(Duration(milliseconds: widget.repeatInitialDelayMs), () {
      if (_repeatKeyId != id) return;
      _repeatTimer =
          Timer.periodic(Duration(milliseconds: widget.repeatIntervalMs), (_) {
        if (_repeatKeyId != id) {
          _repeatTimer?.cancel();
          return;
        }
        // For repeat, emit raw characters (don't toggle shift state here)
        if (key.kind == _KeyKind.char) {
          String ch = (_shift || _caps) ? key.label.toUpperCase() : key.label;
          widget.onTextInput(ch);
        } else if (key.kind == _KeyKind.backspace) {
          widget.onTextInput('\b');
        } else if (key.kind == _KeyKind.space) {
          widget.onTextInput(' ');
        }
      });
    });
  }

  void _endPress(int id) {
    if (_pressedKeyId == id) setState(() => _pressedKeyId = null);
    if (_repeatKeyId == id) {
      _repeatKeyId = null;
      _repeatTimer?.cancel();
      _repeatTimer = null;
    }
  }

  // ── Footer ───────────────────────────────────────────────────────────────────
  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      color: const Color(0xFF0D0505),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Maya',
              style: TextStyle(
                  color: _kTextDim, fontSize: 11, fontWeight: FontWeight.w600)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text('•', style: TextStyle(color: _kTextDim, fontSize: 11)),
          ),
          Text('Junoverse AI',
              style: TextStyle(
                  color: _kTextDim, fontSize: 11, fontWeight: FontWeight.w600)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text('•', style: TextStyle(color: _kTextDim, fontSize: 11)),
          ),
          Text('Privacy',
              style: TextStyle(
                  color: _kTextDim, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

// ── Wave painter ──────────────────────────────────────────────────────────────
class _WavePainter extends CustomPainter {
  final List<double> samples;
  final int offset;
  final Color color;
  final bool active;

  const _WavePainter({
    required this.samples,
    required this.offset,
    required this.color,
    required this.active,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    final n = samples.length;
    final midY = size.height / 2;
    final amp = size.height * 0.38;

    for (int i = 0; i < n; i++) {
      final idx = (offset + i) % n;
      final x = (i / (n - 1)) * size.width;
      final y = midY + samples[idx] * amp;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    if (!active) {
      // flat line when idle
      final flatPath = Path()
        ..moveTo(0, midY)
        ..lineTo(size.width, midY);
      canvas.drawPath(flatPath, paint..color = color.withValues(alpha: 0.4));
      return;
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.offset != offset || old.active != active || old.color != color;
}
