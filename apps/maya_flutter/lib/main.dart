import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app/maya_app.dart';
import 'src/rust_bridge.dart' as rust_bridge;
import 'features/overlay/overlay_window_service.dart';
import 'features/voice/presentation/voice_dictation_overlay.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Initialize Rust bridge at startup (non-blocking; prints diagnostics if load fails).
  if (Platform.isWindows) {
    rust_bridge.initializeRustBridge();
  }

  final startupMode = _parseStartupMode(args);

  // Optionally create a Rust native window and send a test message when
  // `--rust-window` is passed on the command line. Ensure the compiled
  // `maya_rust_window.dll` is next to the Flutter exe or on PATH.
  if (args.contains('--rust-window')) {
    try {
      rust_bridge.createRustWindow();
      // small delay to allow window thread to initialize
      await Future.delayed(Duration(milliseconds: 150));
      rust_bridge.sendToRust('Hello from Flutter');
    } catch (e) {
      // ignore if DLL isn't present or on unsupported platforms
      debugPrint('Rust bridge error: $e');
    }
  }

  if (startupMode == MayaStartupMode.shell) {
    // R6: Start overlay window service (wires R5 hotkeys → overlay toggle)
    OverlayWindowService.instance.start();
    // Voice overlay: wires Ctrl+Shift+R → voice dictation overlay
    VoiceOverlayService.instance.start();
  }

  runApp(ProviderScope(child: MayaApp(startupMode: startupMode)));
}

MayaStartupMode _parseStartupMode(List<String> args) {
  if (args.contains('--keyboard-window')) {
    return MayaStartupMode.keyboardWindow;
  }
  if (args.contains('--smart-keyboard')) {
    return MayaStartupMode.smartKeyboardWindow;
  }
  return MayaStartupMode.shell;
}
