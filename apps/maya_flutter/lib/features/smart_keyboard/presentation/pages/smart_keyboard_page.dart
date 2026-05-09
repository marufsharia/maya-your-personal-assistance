/// Smart Keyboard page wrapper for integration with Maya shell

import 'package:flutter/material.dart';
import 'package:maya_flutter/features/smart_keyboard/presentation/screens/smart_keyboard_screen.dart';

/// Desktop page entry point for the smart keyboard feature
class SmartKeyboardPage extends StatelessWidget {
  const SmartKeyboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SmartKeyboardScreen();
  }
}
