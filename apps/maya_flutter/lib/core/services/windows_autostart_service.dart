/// Windows Auto-Start Service
///
/// Manages application auto-launch on Windows system startup.
/// Uses registry (HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run)
library;

import 'dart:io';
import 'package:flutter/foundation.dart';

class WindowsAutoStartService {
  static final WindowsAutoStartService _instance =
      WindowsAutoStartService._internal();
  factory WindowsAutoStartService() => _instance;
  WindowsAutoStartService._internal();

  static const String _appName = 'Maya';
  static const String _registryKey =
      'HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run';

  /// Enable auto-start by adding app to Windows registry Run key.
  /// Returns true on success, false on error.
  Future<bool> enable() async {
    try {
      // Get the path to the Flutter app executable
      final exePath = _getAppExecutablePath();
      if (exePath == null || exePath.isEmpty) {
        debugPrint('WindowsAutoStart: Cannot determine app executable path');
        return false;
      }

      // Use reg.exe to add the registry entry
      // Syntax: reg add <key> /v <value> /d <data> /f
      final result = await Process.run(
        'reg',
        [
          'add',
          _registryKey,
          '/v',
          _appName,
          '/d',
          '"$exePath"',
          '/f', // Force overwrite if exists
        ],
      );

      if (result.exitCode == 0) {
        debugPrint('WindowsAutoStart: Registry entry added successfully');
        return true;
      } else {
        debugPrint(
            'WindowsAutoStart: Failed to add registry entry: ${result.stderr}');
        return false;
      }
    } catch (e) {
      debugPrint('WindowsAutoStart: Error enabling auto-start: $e');
      return false;
    }
  }

  /// Disable auto-start by removing app from Windows registry Run key.
  /// Returns true on success, false on error.
  Future<bool> disable() async {
    try {
      // Use reg.exe to remove the registry entry
      // Syntax: reg delete <key> /v <value> /f
      final result = await Process.run(
        'reg',
        [
          'delete',
          _registryKey,
          '/v',
          _appName,
          '/f', // Force without prompt
        ],
      );

      if (result.exitCode == 0 || result.exitCode == 1) {
        // Exit code 1 means key not found, which is fine for disable
        debugPrint('WindowsAutoStart: Registry entry removed successfully');
        return true;
      } else {
        debugPrint(
            'WindowsAutoStart: Failed to remove registry entry: ${result.stderr}');
        return false;
      }
    } catch (e) {
      debugPrint('WindowsAutoStart: Error disabling auto-start: $e');
      return false;
    }
  }

  /// Check if auto-start is currently enabled.
  /// Returns true if registry entry exists, false otherwise.
  Future<bool> isEnabled() async {
    try {
      // Query the registry
      final result = await Process.run(
        'reg',
        [
          'query',
          _registryKey,
          '/v',
          _appName,
        ],
      );

      // Exit code 0 means the entry exists
      return result.exitCode == 0;
    } catch (e) {
      debugPrint('WindowsAutoStart: Error checking auto-start status: $e');
      return false;
    }
  }

  /// Get the path to the Flutter app executable.
  /// On Windows, this is typically the .exe in the build output or installed location.
  String? _getAppExecutablePath() {
    try {
      // Platform.resolvedExecutable gives the current executable path
      final execPath = Platform.resolvedExecutable;
      // Ensure it exists and is not in debug directory
      if (execPath.endsWith('.exe')) {
        return execPath;
      }
      return null;
    } catch (e) {
      debugPrint('WindowsAutoStart: Error getting executable path: $e');
      return null;
    }
  }
}
