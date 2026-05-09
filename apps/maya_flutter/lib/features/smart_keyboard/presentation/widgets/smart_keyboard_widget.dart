/// Main keyboard widget - combines all rows into a complete keyboard

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/widgets/keyboard_row_widget.dart';
import 'package:maya_flutter/features/smart_keyboard/utils/keyboard_suggestion_engine.dart';

/// Complete on-screen keyboard widget
class SmartKeyboardWidget extends StatefulWidget {
  final KeyboardLayout layout;
  final KeyboardTheme theme;
  final KeyboardLayoutPreference preference;
  final Function(String text) onTextInput;
  final Function(KeyboardKey key)? onSpecialKeyPressed;
  final bool isVoiceActive;
  final VoidCallback? onVoiceToggle;
  final VoidCallback? onSettingsOpen;
  final VoidCallback? onClipboardPaste;
  final List<String> personalDictionaryWords;

  const SmartKeyboardWidget({
    Key? key,
    required this.layout,
    required this.theme,
    required this.preference,
    required this.onTextInput,
    this.onSpecialKeyPressed,
    this.isVoiceActive = false,
    this.onVoiceToggle,
    this.onSettingsOpen,
    this.onClipboardPaste,
    this.personalDictionaryWords = const [],
  }) : super(key: key);

  @override
  State<SmartKeyboardWidget> createState() => _SmartKeyboardWidgetState();
}

class _SmartKeyboardWidgetState extends State<SmartKeyboardWidget> {
  bool _shiftActive = false;
  bool _altActive = false;
  bool _ctrlActive = false;
  String _currentText = '';
  List<String> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    _refreshSuggestions();
  }

  @override
  void didUpdateWidget(covariant SmartKeyboardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.language != widget.layout.language ||
        oldWidget.preference.maxSuggestions !=
            widget.preference.maxSuggestions ||
        oldWidget.preference.enableWordSuggestions !=
            widget.preference.enableWordSuggestions ||
        !listEquals(
          oldWidget.personalDictionaryWords,
          widget.personalDictionaryWords,
        )) {
      _refreshSuggestions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return Container(
      decoration: BoxDecoration(
        color: Color(theme.backgroundColor),
        borderRadius: BorderRadius.circular(theme.cornerRadius),
        border: Border.all(
          color: Color(theme.secondaryColor).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with language and settings
          _buildHeader(theme),

          if (widget.preference.enableWordSuggestions)
            _buildSuggestionStrip(theme),

          // Keyboard rows
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final row in widget.layout.rows)
                  KeyboardRowWidget(
                    row: row,
                    theme: theme,
                    onKeyPressed: _handleKeyPress,
                    onKeyLongPressed: _handleKeyLongPress,
                  ),
              ],
            ),
          ),

          // Bottom toolbar
          _buildToolbar(theme),
        ],
      ),
    );
  }

  Widget _buildHeader(KeyboardTheme theme) {
    return Container(
      decoration: BoxDecoration(
        color: Color(theme.primaryColor).withOpacity(0.1),
        border: Border(
          bottom: BorderSide(
            color: Color(theme.secondaryColor).withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Language display
          Expanded(
            child: Text(
              widget.layout.languageName,
              style: TextStyle(
                color: Color(theme.textColor),
                fontSize: theme.fontSize * 0.9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Modifier status indicators
          Row(
            children: [
              if (_shiftActive)
                _buildModifierIndicator('⇧', theme, Colors.orange),
              if (_ctrlActive)
                _buildModifierIndicator('Ctrl', theme, Colors.blue),
              if (_altActive)
                _buildModifierIndicator('Alt', theme, Colors.green),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModifierIndicator(
      String label, KeyboardTheme theme, Color color) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.3),
        border: Border.all(color: color.withOpacity(0.6), width: 1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: theme.fontSize * 0.7,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildToolbar(KeyboardTheme theme) {
    return Container(
      decoration: BoxDecoration(
        color: Color(theme.primaryColor).withOpacity(0.1),
        border: Border(
          top: BorderSide(
            color: Color(theme.secondaryColor).withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Voice toggle button
          if (widget.onVoiceToggle != null)
            _buildToolbarButton(
              icon: Icons.mic,
              isActive: widget.isVoiceActive,
              onPressed: widget.onVoiceToggle!,
              theme: theme,
              label: 'Voice',
            ),

          const SizedBox(width: 4),

          // Settings button
          if (widget.onSettingsOpen != null)
            _buildToolbarButton(
              icon: Icons.settings,
              onPressed: widget.onSettingsOpen!,
              theme: theme,
              label: 'Settings',
            ),

          if (widget.onClipboardPaste != null) ...[
            const SizedBox(width: 4),
            _buildToolbarButton(
              icon: Icons.content_paste,
              onPressed: _handleClipboardPaste,
              theme: theme,
              label: 'Paste Clipboard',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSuggestionStrip(KeyboardTheme theme) {
    if (_suggestions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final suggestion in _suggestions)
            ActionChip(
              label: Text(
                suggestion,
                style: TextStyle(
                  color: Color(theme.textColor),
                  fontSize: theme.fontSize * 0.82,
                ),
              ),
              backgroundColor: Color(theme.primaryColor).withOpacity(0.1),
              side: BorderSide(
                color: Color(theme.secondaryColor).withOpacity(0.28),
              ),
              onPressed: () => _applySuggestion(suggestion),
            ),
        ],
      ),
    );
  }

  Widget _buildToolbarButton({
    required IconData icon,
    required VoidCallback onPressed,
    required KeyboardTheme theme,
    String? label,
    bool isActive = false,
  }) {
    return Tooltip(
      message: label ?? '',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isActive
                  ? Color(theme.secondaryColor).withOpacity(0.3)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isActive
                    ? Color(theme.secondaryColor)
                    : Color(theme.secondaryColor).withOpacity(0.3),
                width: isActive ? 2 : 1,
              ),
            ),
            child: Icon(
              icon,
              color: Color(theme.textColor),
              size: 20,
            ),
          ),
        ),
      ),
    );
  }

  void _handleKeyPress(KeyboardKey key) {
    widget.onSpecialKeyPressed?.call(key);

    switch (key.keyType) {
      case KeyType.modifier:
        _handleModifier(key.label);
        break;
      case KeyType.action:
        _handleAction(key);
        break;
      case KeyType.character:
      case KeyType.special:
        widget.onTextInput(key.label);
        _appendToBuffer(key.label);
        _resetModifiers();
        break;
      case KeyType.microphone:
        widget.onVoiceToggle?.call();
        break;
      case KeyType.settings:
        widget.onSettingsOpen?.call();
        break;
      default:
        widget.onTextInput(key.label);
        break;
    }
  }

  void _handleKeyLongPress(KeyboardKey key) {
    // Show key info or alternate characters
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(key.description ?? key.label),
        duration: const Duration(milliseconds: 500),
      ),
    );
  }

  void _handleModifier(String label) {
    setState(() {
      if (label.toLowerCase().contains('shift')) {
        _shiftActive = !_shiftActive;
      } else if (label.toLowerCase().contains('ctrl')) {
        _ctrlActive = !_ctrlActive;
      } else if (label.toLowerCase().contains('alt')) {
        _altActive = !_altActive;
      }
    });
  }

  void _handleAction(KeyboardKey key) {
    switch (key.label.toLowerCase()) {
      case 'backspace':
      case 'delete':
        widget.onTextInput('\b'); // Backspace character
        _deleteFromBuffer();
        break;
      case 'enter':
      case 'return':
        widget.onTextInput('\n');
        _resetBuffer();
        break;
      case 'space':
        widget.onTextInput(' ');
        _appendToBuffer(' ');
        break;
      case 'tab':
        widget.onTextInput('\t');
        _appendToBuffer('\t');
        break;
      default:
        break;
    }
    _resetModifiers();
  }

  void _applySuggestion(String suggestion) {
    final insertText = suggestion.endsWith(' ') ? suggestion : '$suggestion ';
    widget.onTextInput(insertText);
    setState(() {
      _currentText = insertText;
    });
    _refreshSuggestions();
    _resetModifiers();
  }

  void _handleClipboardPaste() {
    widget.onClipboardPaste?.call();
    _resetBuffer();
  }

  void _appendToBuffer(String text) {
    setState(() {
      _currentText += text;
    });
    _refreshSuggestions();
  }

  void _deleteFromBuffer() {
    setState(() {
      if (_currentText.isNotEmpty) {
        _currentText = _currentText.substring(0, _currentText.length - 1);
      }
    });
    _refreshSuggestions();
  }

  void _resetBuffer() {
    setState(() {
      _currentText = '';
    });
    _refreshSuggestions();
  }

  void _refreshSuggestions() {
    final suggestions = KeyboardSuggestionEngine.suggest(
      text: _currentText,
      language: widget.layout.language,
      maxSuggestions: widget.preference.maxSuggestions,
      customWords: widget.personalDictionaryWords,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _suggestions = suggestions;
    });
  }

  void _resetModifiers() {
    setState(() {
      _shiftActive = false;
      _ctrlActive = false;
      _altActive = false;
    });
  }
}
