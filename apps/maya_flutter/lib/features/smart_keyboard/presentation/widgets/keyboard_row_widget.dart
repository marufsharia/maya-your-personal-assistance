/// Keyboard row widget - represents a horizontal row of keys

import 'package:flutter/material.dart';
import 'package:maya_flutter/features/smart_keyboard/domain/models/models.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/widgets/keyboard_key_widget.dart';

/// Represents a single row of keyboard keys
class KeyboardRowWidget extends StatelessWidget {
  final KeyboardRow row;
  final KeyboardTheme theme;
  final Function(KeyboardKey) onKeyPressed;
  final Function(KeyboardKey)? onKeyLongPressed;
  final double keyHeight;
  final double spacing;

  const KeyboardRowWidget({
    super.key,
    required this.row,
    required this.theme,
    required this.onKeyPressed,
    this.onKeyLongPressed,
    this.keyHeight = 48,
    this.spacing = 4,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: spacing / 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < row.keys.length; i++)
            _buildKeyWidget(row.keys[i], i),
        ],
      ),
    );
  }

  Widget _buildKeyWidget(KeyboardKey key, int index) {
    final width = _calculateKeyWidth(key);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing / 2),
      child: KeyboardKeyWidget(
        key: ValueKey(key.id),
        keyboardKey: key,
        theme: theme,
        onPressed: () => onKeyPressed(key),
        onLongPress:
            onKeyLongPressed != null ? () => onKeyLongPressed!(key) : null,
        width: width,
        height: keyHeight,
      ),
    );
  }

  /// Calculate appropriate width for a key
  double _calculateKeyWidth(KeyboardKey key) {
    switch (key.keyType) {
      case KeyType.space:
        return 150; // Wide space bar
      case KeyType.modifier:
        return 60; // Slightly wider for Shift, Ctrl, Alt
      case KeyType.action:
        return 60;
      case KeyType.microphone:
        return 55;
      case KeyType.settings:
        return 48;
      case KeyType.character:
      case KeyType.special:
      case KeyType.language:
      default:
        return 48;
    }
  }
}
