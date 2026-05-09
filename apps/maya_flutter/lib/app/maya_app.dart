import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/maya_shell.dart';
import '../features/overlay/maya_overlay_window.dart';
import '../features/smart_keyboard/presentation/screens/smart_keyboard_screen.dart';
import '../features/smart_keyboard/presentation/screens/keyboard_window.dart';
import '../features/voice/presentation/voice_dictation_overlay.dart';

enum MayaStartupMode {
  shell,
  smartKeyboardWindow,
  keyboardWindow,
}

class MayaApp extends StatelessWidget {
  final MayaStartupMode startupMode;

  const MayaApp({super.key, this.startupMode = MayaStartupMode.shell});

  @override
  Widget build(BuildContext context) {
    final isShellMode = startupMode == MayaStartupMode.shell;

    return MaterialApp(
      title: 'Maya',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      builder: (context, child) {
        final builtChild = child ?? const SizedBox.shrink();
        if (!isShellMode) {
          return builtChild;
        }
        return MayaOverlayLayer(
          child: VoiceDictationOverlayLayer(child: builtChild),
        );
      },
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    switch (startupMode) {
      case MayaStartupMode.shell:
        return const MayaShell();
      case MayaStartupMode.smartKeyboardWindow:
        return const SmartKeyboardScreen();
      case MayaStartupMode.keyboardWindow:
        return const KeyboardWindow();
    }
  }
}
