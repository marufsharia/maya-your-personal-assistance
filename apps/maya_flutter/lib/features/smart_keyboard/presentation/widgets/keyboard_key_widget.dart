/// Individual keyboard key widget

import 'package:flutter/material.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';

/// Represents a single key on the on-screen keyboard
class KeyboardKeyWidget extends StatefulWidget {
  final KeyboardKey keyboardKey;
  final KeyboardTheme theme;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double width;
  final double height;
  final TextStyle? textStyle;

  const KeyboardKeyWidget({
    super.key,
    required this.keyboardKey,
    required this.theme,
    this.onPressed,
    this.onLongPress,
    this.width = 48,
    this.height = 48,
    this.textStyle,
  });

  @override
  State<KeyboardKeyWidget> createState() => _KeyboardKeyWidgetState();
}

class _KeyboardKeyWidgetState extends State<KeyboardKeyWidget> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final keyboardKey = widget.keyboardKey;

    // Determine key color based on type
    final keyColor = _getKeyColor(theme);
    final textColor = Color(theme.textColor);

    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: keyboardKey.description ?? '',
        child: InkWell(
          onTap: widget.onPressed,
          onLongPress: widget.onLongPress,
          onHighlightChanged: (value) {
            setState(() => _isPressed = value);
          },
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: _isPressed
                  ? Color(theme.primaryColor).withValues(alpha: 0.8)
                  : keyColor,
              borderRadius: BorderRadius.circular(theme.cornerRadius),
              border: Border.all(
                color: Color(theme.secondaryColor).withOpacity(0.3),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 2,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Main label
                Text(
                  keyboardKey.label,
                  style: widget.textStyle ??
                      TextStyle(
                        color: textColor,
                        fontSize: theme.fontSize,
                        fontWeight: FontWeight.w500,
                        fontFamily: theme.fontFamily,
                      ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                // Secondary label (if any)
                if (keyboardKey.secondaryLabel != null &&
                    keyboardKey.secondaryLabel!.isNotEmpty)
                  Text(
                    keyboardKey.secondaryLabel!,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.7),
                      fontSize: theme.fontSize * 0.6,
                      fontFamily: theme.fontFamily,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Get appropriate color based on key type
  Color _getKeyColor(KeyboardTheme theme) {
    final baseColor = Color(theme.backgroundColor);

    switch (widget.keyboardKey.keyType) {
      case KeyType.modifier:
        return Color(theme.secondaryColor).withValues(alpha: 0.3);
      case KeyType.action:
        return Color(theme.secondaryColor).withValues(alpha: 0.2);
      case KeyType.microphone:
        return Color(0xFF4CAF50).withValues(alpha: 0.2); // Green for microphone
      case KeyType.settings:
        return Color(0xFF2196F3).withValues(alpha: 0.2); // Blue for settings
      case KeyType.language:
        return Color(0xFFFFC107).withValues(alpha: 0.2); // Amber for language
      case KeyType.space:
      case KeyType.character:
      case KeyType.special:
      default:
        return baseColor;
    }
  }
}

/// Large key for space bar or special keys
class LargeKeyboardKeyWidget extends KeyboardKeyWidget {
  const LargeKeyboardKeyWidget({
    super.key,
    required KeyboardKey keyboardKey,
    required KeyboardTheme theme,
    VoidCallback? onPressed,
    VoidCallback? onLongPress,
    double width = 200,
    double height = 48,
  }) : super(
          keyboardKey: keyboardKey,
          theme: theme,
          onPressed: onPressed,
          onLongPress: onLongPress,
          width: width,
          height: height,
        );
}
