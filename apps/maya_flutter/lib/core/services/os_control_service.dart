/// R7: OS Control Service
///
/// Production-ready OS bridge service for Maya.
/// Supports:
/// - GUI app launching
/// - Shell commands
/// - Process management
/// - Window management
/// - Volume control
/// - System info
library;

import 'dart:io';

import 'package:flutter/foundation.dart';

import '../native/rust_bridge.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Models
// ─────────────────────────────────────────────────────────────────────────────

class CommandResult {
  final bool ok;
  final int exitCode;
  final String stdout;
  final String stderr;

  const CommandResult({
    required this.ok,
    required this.exitCode,
    required this.stdout,
    required this.stderr,
  });

  factory CommandResult.fromMap(Map<String, dynamic> m) {
    return CommandResult(
      ok: m['ok'] == true,
      exitCode: (m['exit_code'] as num?)?.toInt() ?? -1,
      stdout: m['stdout']?.toString() ?? '',
      stderr: m['stderr']?.toString() ?? '',
    );
  }

  bool get succeeded => ok && exitCode == 0;
}

// ─────────────────────────────────────────────────────────────────────────────
// Service
// ─────────────────────────────────────────────────────────────────────────────

class OsControlService {
  OsControlService._();

  static final instance = OsControlService._();

  bool get _available => RustBridge.isConfigured || RustBridge.initialize();

  // ==========================================================================
  // GUI APP LAUNCHING
  // ==========================================================================

  /// Launch GUI apps safely.
  ///
  /// Examples:
  /// - mspaint
  /// - notepad
  /// - calc
  /// - ms-settings:
  /// - https://google.com
  ///
  /// IMPORTANT:
  /// This DOES NOT use runCommand().
  Future<bool> launchApp(
    String target, {
    List<String> args = const [],
  }) async {
    if (!_available) return false;

    try {
      target = target.trim();

      // Remove accidental wrapping slashes
      if (target.startsWith('\\') && target.endsWith('\\')) {
        target = target.replaceAll(RegExp(r'^\\+|\\+$'), '');
      }

      debugPrint('OsControlService: launching -> $target');

      final result = RustBridge.launchApp(
        target,
        args: args,
      );

      debugPrint('Launch result -> $result');

      if (result['ok'] == true) return true;

      // Fallback: on Windows, try using the shell `start` command which can
      // resolve executables and URI schemes that CreateProcess may not find.
      try {
        if (Platform.isWindows) {
          // Use PowerShell Start-Process which better handles executables,
          // URIs and quoting. Build a safe argument list by escaping single
          // quotes for PowerShell string literals.
          final escapedTarget = target.replaceAll("'", "''");
          final argList =
              args.map((a) => "'${a.replaceAll("'", "''")}'").join(',');

          final psCmd = argList.isEmpty
              ? "Start-Process -FilePath '${escapedTarget}' -WindowStyle Normal"
              : "Start-Process -FilePath '${escapedTarget}' -ArgumentList ${argList} -WindowStyle Normal";

          final proc = await Process.run(
              'powershell.exe', ['-NoProfile', '-Command', psCmd]);
          debugPrint('PowerShell exitCode: ${proc.exitCode}');
          debugPrint('PowerShell stdout: ${proc.stdout}');
          debugPrint('PowerShell stderr: ${proc.stderr}');

          return proc.exitCode == 0;
        }
      } catch (e) {
        debugPrint('launchApp fallback error: $e');
      }

      return false;
    } catch (e) {
      debugPrint('launchApp error: $e');
      return false;
    }
  }

  // ==========================================================================
  // TERMINAL COMMANDS
  // ==========================================================================

  /// ONLY for terminal commands.
  ///
  /// Examples:
  /// - ipconfig
  /// - ping
  /// - dir
  /// - tasklist
  ///
  /// DO NOT use for GUI apps.
  CommandResult runCommand(String command) {
    if (!_available) {
      return const CommandResult(
        ok: false,
        exitCode: -1,
        stdout: '',
        stderr: 'Rust bridge unavailable',
      );
    }

    try {
      debugPrint('Running shell command -> $command');

      final result = RustBridge.runCommand(command);

      debugPrint('Shell result -> $result');

      return CommandResult.fromMap(result);
    } catch (e) {
      debugPrint('runCommand error: $e');

      return CommandResult(
        ok: false,
        exitCode: -1,
        stdout: '',
        stderr: e.toString(),
      );
    }
  }

  // ==========================================================================
  // PROCESS MANAGEMENT
  // ==========================================================================

  bool killProcess(String nameOrPid) {
    if (!_available) return false;

    try {
      return RustBridge.killProcess(nameOrPid)['ok'] == true;
    } catch (e) {
      debugPrint('killProcess error: $e');
      return false;
    }
  }

  List<WindowInfo> listWindows() {
    if (!_available) return const [];

    try {
      return RustBridge.listWindows()
          .map(WindowInfo.fromMap)
          .toList(growable: false);
    } catch (e) {
      debugPrint('listWindows error: $e');
      return const [];
    }
  }

  List<ProcessInfo> getRunningProcesses() {
    if (!_available) return const [];

    try {
      return RustBridge.getRunningProcesses()
          .map(ProcessInfo.fromMap)
          .toList(growable: false);
    } catch (e) {
      debugPrint('getRunningProcesses error: $e');
      return const [];
    }
  }

  SystemInfo? getSystemInfo() {
    if (!_available) return null;

    try {
      return SystemInfo.fromMap(RustBridge.getSystemInfo());
    } catch (e) {
      debugPrint('getSystemInfo error: $e');
      return null;
    }
  }

  // ==========================================================================
  // WINDOWS
  // ==========================================================================

  bool focusWindow(String title) {
    if (!_available) return false;

    try {
      return RustBridge.focusWindow(title)['ok'] == true;
    } catch (e) {
      debugPrint('focusWindow error: $e');
      return false;
    }
  }

  bool minimizeWindow(String title) {
    if (!_available) return false;

    try {
      return RustBridge.minimizeWindow(title)['ok'] == true;
    } catch (e) {
      debugPrint('minimizeWindow error: $e');
      return false;
    }
  }

  bool maximizeWindow(String title) {
    if (!_available) return false;

    try {
      return RustBridge.maximizeWindow(title)['ok'] == true;
    } catch (e) {
      debugPrint('maximizeWindow error: $e');
      return false;
    }
  }

  bool closeWindow(String title) {
    if (!_available) return false;

    try {
      return RustBridge.closeWindow(title)['ok'] == true;
    } catch (e) {
      debugPrint('closeWindow error: $e');
      return false;
    }
  }

  // ==========================================================================
  // VOLUME
  // ==========================================================================

  int? getVolume() {
    if (!_available) return null;

    try {
      final result = RustBridge.getVolume();

      if (result['ok'] == true) {
        return (result['volume'] as num?)?.toInt();
      }
    } catch (e) {
      debugPrint('getVolume error: $e');
    }

    return null;
  }

  bool setVolume(int level) {
    if (!_available) return false;

    try {
      return RustBridge.setVolume(level)['ok'] == true;
    } catch (e) {
      debugPrint('setVolume error: $e');
      return false;
    }
  }
}

class SystemInfo {
  final String os;
  final String osVersion;
  final String arch;
  final int cpuCores;
  final int totalRamMb;
  final int diskFreeGb;
  const SystemInfo({
    required this.os,
    required this.osVersion,
    required this.arch,
    required this.cpuCores,
    required this.totalRamMb,
    required this.diskFreeGb,
  });
  factory SystemInfo.fromMap(Map<String, dynamic> m) => SystemInfo(
        os: m['os'] as String? ?? '',
        osVersion: m['os_version'] as String? ?? '',
        arch: m['arch'] as String? ?? '',
        cpuCores: (m['cpu_cores'] as num?)?.toInt() ?? 0,
        totalRamMb: (m['total_ram_mb'] as num?)?.toInt() ?? 0,
        diskFreeGb: (m['disk_free_gb'] as num?)?.toInt() ?? 0,
      );
}

class WindowInfo {
  final String title;
  final int pid;
  final int hwnd;

  const WindowInfo({
    required this.title,
    required this.pid,
    required this.hwnd,
  });

  factory WindowInfo.fromMap(Map<String, dynamic> m) => WindowInfo(
        title: m['title'] as String? ?? '',
        pid: (m['pid'] as num?)?.toInt() ?? 0,
        hwnd: (m['hwnd'] as num?)?.toInt() ?? 0,
      );

  @override
  String toString() => 'WindowInfo(title: $title, pid: $pid)';
}

class ProcessInfo {
  final int pid;
  final String name;
  final int threads;

  const ProcessInfo({
    required this.pid,
    required this.name,
    required this.threads,
  });

  factory ProcessInfo.fromMap(Map<String, dynamic> m) => ProcessInfo(
        pid: (m['pid'] as num?)?.toInt() ?? 0,
        name: m['name'] as String? ?? '',
        threads: (m['threads'] as num?)?.toInt() ?? 0,
      );

  @override
  String toString() => 'ProcessInfo(pid: $pid, name: $name)';
}
