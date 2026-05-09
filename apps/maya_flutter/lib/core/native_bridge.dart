/// Maya Native Bridge - FFI Integration
///
/// This module provides the Dart FFI bindings to communicate with the
/// Rust maya_core library for native operations like:
/// - Clipboard monitoring
/// - Text injection (voice typing)
/// - Global hotkeys
/// - Database operations
/// - Window management
library;

import 'dart:ffi';
import 'dart:convert';
import 'dart:io';

import 'package:ffi/ffi.dart';

// ── Type Definitions ──────────────────────────────────────────────────────────

// Function signatures from Rust
typedef MayaHealthNative = Pointer<Utf8> Function();
typedef MayaHealthDart = Pointer<Utf8> Function();

typedef MayaEchoNative = Pointer<Utf8> Function(Pointer<Utf8> input);
typedef MayaEchoDart = Pointer<Utf8> Function(Pointer<Utf8> input);

typedef MayaStringFreeNative = Void Function(Pointer<Utf8> ptr);
typedef MayaStringFreeDart = void Function(Pointer<Utf8> ptr);

typedef MayaTypeTextNative = Uint8 Function(Pointer<Utf8> text);
typedef MayaTypeTextDart = int Function(Pointer<Utf8> text);

typedef MayaGetFocusedWindowNative = Pointer<Utf8> Function();
typedef MayaGetFocusedWindowDart = Pointer<Utf8> Function();

typedef MayaStartListenerNative = Uint8 Function();
typedef MayaStartListenerDart = int Function();

typedef MayaStopListenerNative = Uint8 Function();
typedef MayaStopListenerDart = int Function();

typedef MayaListenerStatusNative = Uint8 Function();
typedef MayaListenerStatusDart = int Function();

typedef MayaGetLatestItemsNative = Pointer<Utf8> Function(Uint32 limit);
typedef MayaGetLatestItemsDart = Pointer<Utf8> Function(int limit);

typedef MayaClearHistoryNative = Void Function();
typedef MayaClearHistoryDart = void Function();

typedef MayaProcessTextNative = Pointer<Utf8> Function(Pointer<Utf8> input);
typedef MayaProcessTextDart = Pointer<Utf8> Function(Pointer<Utf8> input);

typedef MayaDbInitNative = Uint8 Function(Pointer<Utf8> path);
typedef MayaDbInitDart = int Function(Pointer<Utf8> path);

typedef MayaDbAddNative = Int64 Function(Pointer<Utf8> jsonEntry);
typedef MayaDbAddDart = int Function(Pointer<Utf8> jsonEntry);

typedef MayaDbGetNative = Pointer<Utf8> Function(
    Uint32 limit, Pointer<Utf8> search);
typedef MayaDbGetDart = Pointer<Utf8> Function(int limit, Pointer<Utf8> search);

typedef MayaDbClearNative = Int64 Function();
typedef MayaDbClearDart = int Function();

typedef MayaStartHotkeyNative = Uint8 Function();
typedef MayaStartHotkeyDart = int Function();

typedef MayaStopHotkeyNative = Uint8 Function();
typedef MayaStopHotkeyDart = int Function();

typedef MayaHotkeyStatusNative = Uint8 Function();
typedef MayaHotkeyStatusDart = int Function();

typedef MayaPopHotkeyNative = Pointer<Utf8> Function();
typedef MayaPopHotkeyDart = Pointer<Utf8> Function();

typedef MayaRunCommandNative = Pointer<Utf8> Function(Pointer<Utf8> cmd);
typedef MayaRunCommandDart = Pointer<Utf8> Function(Pointer<Utf8> cmd);

typedef MayaListWindowsNative = Pointer<Utf8> Function();
typedef MayaListWindowsDart = Pointer<Utf8> Function();

typedef MayaFocusWindowNative = Pointer<Utf8> Function(Pointer<Utf8> title);
typedef MayaFocusWindowDart = Pointer<Utf8> Function(Pointer<Utf8> title);

typedef MayaMinimizeWindowNative = Pointer<Utf8> Function(Pointer<Utf8> title);
typedef MayaMinimizeWindowDart = Pointer<Utf8> Function(Pointer<Utf8> title);

typedef MayaMaximizeWindowNative = Pointer<Utf8> Function(Pointer<Utf8> title);
typedef MayaMaximizeWindowDart = Pointer<Utf8> Function(Pointer<Utf8> title);

typedef MayaCloseWindowNative = Pointer<Utf8> Function(Pointer<Utf8> title);
typedef MayaCloseWindowDart = Pointer<Utf8> Function(Pointer<Utf8> title);

typedef MayaGetRunningProcessesNative = Pointer<Utf8> Function();
typedef MayaGetRunningProcessesDart = Pointer<Utf8> Function();

typedef MayaGetVolumeNative = Pointer<Utf8> Function();
typedef MayaGetVolumeDart = Pointer<Utf8> Function();

typedef MayaSetVolumeNative = Pointer<Utf8> Function(Uint8 level);
typedef MayaSetVolumeDart = Pointer<Utf8> Function(int level);

typedef MayaGetSystemInfoNative = Pointer<Utf8> Function();
typedef MayaGetSystemInfoDart = Pointer<Utf8> Function();

typedef MayaLaunchAppNative = Pointer<Utf8> Function(
    Pointer<Utf8> path, Pointer<Utf8> argsJson);
typedef MayaLaunchAppDart = Pointer<Utf8> Function(
    Pointer<Utf8> path, Pointer<Utf8> argsJson);

typedef MayaKillProcessNative = Pointer<Utf8> Function(Pointer<Utf8> nameOrPid);
typedef MayaKillProcessDart = Pointer<Utf8> Function(Pointer<Utf8> nameOrPid);

// ── Native Bridge Class ───────────────────────────────────────────────────────

/// Main class for interacting with the Rust maya_core library.
///
/// Usage:
/// ```dart
/// final bridge = NativeBridge();
/// final health = bridge.health();
/// bridge.typeText('Hello World');
/// ```
class NativeBridge {
  late DynamicLibrary _lib;

  // FFI functions
  late MayaHealthDart _mayaHealth;
  late MayaEchoDart _mayaEcho;
  late MayaStringFreeDart _mayaStringFree;
  late MayaTypeTextDart _mayaTypeText;
  late MayaGetFocusedWindowDart _mayaGetFocusedWindow;
  late MayaStartListenerDart _mayaStartListener;
  late MayaStopListenerDart _mayaStopListener;
  late MayaListenerStatusDart _mayaListenerStatus;
  late MayaGetLatestItemsDart _mayaGetLatestItems;
  late MayaClearHistoryDart _mayaClearHistory;
  late MayaProcessTextDart _mayaProcessText;
  late MayaDbInitDart _mayaDbInit;
  late MayaDbAddDart _mayaDbAdd;
  late MayaDbGetDart _mayaDbGet;
  late MayaDbClearDart _mayaDbClear;
  late MayaStartHotkeyDart _mayaStartHotkey;
  late MayaStopHotkeyDart _mayaStopHotkey;
  late MayaHotkeyStatusDart _mayaHotkeyStatus;
  late MayaPopHotkeyDart _mayaPopHotkey;
  late MayaLaunchAppDart _mayaLaunchApp;
  late MayaKillProcessDart _mayaKillProcess;
  late MayaRunCommandDart _mayaRunCommand;
  late MayaListWindowsDart _mayaListWindows;
  late MayaFocusWindowDart _mayaFocusWindow;
  late MayaMinimizeWindowDart _mayaMinimizeWindow;
  late MayaMaximizeWindowDart _mayaMaximizeWindow;
  late MayaCloseWindowDart _mayaCloseWindow;
  late MayaGetRunningProcessesDart _mayaGetRunningProcesses;
  late MayaGetVolumeDart _mayaGetVolume;
  late MayaSetVolumeDart _mayaSetVolume;
  late MayaGetSystemInfoDart _mayaGetSystemInfo;

  bool _isInitialized = false;

  NativeBridge() {
    _loadLibrary();
  }

  /// Load the native library based on platform
  void _loadLibrary() {
    if (_isInitialized) return;

    String libName;
    if (Platform.isWindows) {
      libName = 'maya_core.dll';
    } else if (Platform.isMacOS) {
      libName = 'libmaya_core.dylib';
    } else if (Platform.isLinux) {
      libName = 'libmaya_core.so';
    } else {
      throw UnsupportedError(
          'Unsupported platform: ${Platform.operatingSystem}');
    }

    // Try multiple paths - order matters (most likely first)
    List<String> searchPaths = [
      // Flutter asset path (bundled with app)
      'assets/native/$libName',
      // Current directory
      libName,
      // Relative to executable
      '${Directory.current.path}${Platform.pathSeparator}$libName',
      // Build output paths
      '${Directory.current.path}${Platform.pathSeparator}build${Platform.pathSeparator}windows${Platform.pathSeparator}x64${Platform.pathSeparator}release${Platform.pathSeparator}bundle${Platform.pathSeparator}$libName',
      '..${Platform.pathSeparator}apps${Platform.pathSeparator}maya_core${Platform.pathSeparator}target${Platform.pathSeparator}release${Platform.pathSeparator}$libName',
    ];

    DynamicLibrary? lib;
    for (final path in searchPaths) {
      try {
        lib = DynamicLibrary.open(path);
        break;
      } catch (_) {
        continue;
      }
    }

    if (lib == null) {
      throw Exception(
          'Failed to load $libName from any search path. Searched: $searchPaths');
    }

    _lib = lib;
    _bindFunctions();
    _isInitialized = true;
  }

  /// Bind all FFI functions
  void _bindFunctions() {
    // Basic FFI
    _mayaHealth = _lib
        .lookup<NativeFunction<MayaHealthNative>>('maya_health')
        .asFunction();

    _mayaEcho =
        _lib.lookup<NativeFunction<MayaEchoNative>>('maya_echo').asFunction();

    _mayaStringFree = _lib
        .lookup<NativeFunction<MayaStringFreeNative>>('maya_string_free')
        .asFunction();

    // Typing
    _mayaTypeText = _lib
        .lookup<NativeFunction<MayaTypeTextNative>>('maya_type_text')
        .asFunction();

    _mayaGetFocusedWindow = _lib
        .lookup<NativeFunction<MayaGetFocusedWindowNative>>(
            'maya_get_focused_window')
        .asFunction();

    // Clipboard Listener
    _mayaStartListener = _lib
        .lookup<NativeFunction<MayaStartListenerNative>>('maya_start_listener')
        .asFunction();

    _mayaStopListener = _lib
        .lookup<NativeFunction<MayaStopListenerNative>>('maya_stop_listener')
        .asFunction();

    _mayaListenerStatus = _lib
        .lookup<NativeFunction<MayaListenerStatusNative>>(
            'maya_listener_status')
        .asFunction();

    _mayaGetLatestItems = _lib
        .lookup<NativeFunction<MayaGetLatestItemsNative>>(
            'maya_get_latest_items')
        .asFunction();

    _mayaClearHistory = _lib
        .lookup<NativeFunction<MayaClearHistoryNative>>('maya_clear_history')
        .asFunction();

    // Text Processing
    _mayaProcessText = _lib
        .lookup<NativeFunction<MayaProcessTextNative>>('maya_process_text')
        .asFunction();

    // Database
    _mayaDbInit = _lib
        .lookup<NativeFunction<MayaDbInitNative>>('maya_db_init')
        .asFunction();

    _mayaDbAdd = _lib
        .lookup<NativeFunction<MayaDbAddNative>>('maya_db_add')
        .asFunction();

    _mayaDbGet = _lib
        .lookup<NativeFunction<MayaDbGetNative>>('maya_db_get')
        .asFunction();

    _mayaDbClear = _lib
        .lookup<NativeFunction<MayaDbClearNative>>('maya_db_clear')
        .asFunction();

    // Hotkeys
    _mayaStartHotkey = _lib
        .lookup<NativeFunction<MayaStartHotkeyNative>>('maya_hotkey_start')
        .asFunction();

    _mayaStopHotkey = _lib
        .lookup<NativeFunction<MayaStopHotkeyNative>>('maya_hotkey_stop')
        .asFunction();

    _mayaHotkeyStatus = _lib
        .lookup<NativeFunction<MayaHotkeyStatusNative>>('maya_hotkey_status')
        .asFunction();

    _mayaPopHotkey = _lib
        .lookup<NativeFunction<MayaPopHotkeyNative>>('maya_hotkey_poll')
        .asFunction();

    // OS Control
    _mayaLaunchApp = _lib
        .lookup<NativeFunction<MayaLaunchAppNative>>('maya_launch_app')
        .asFunction();

    _mayaKillProcess = _lib
        .lookup<NativeFunction<MayaKillProcessNative>>('maya_kill_process')
        .asFunction();

    // OS Control Extended
    _mayaRunCommand = _lib
        .lookup<NativeFunction<MayaRunCommandNative>>('maya_run_command')
        .asFunction();

    _mayaListWindows = _lib
        .lookup<NativeFunction<MayaListWindowsNative>>('maya_list_windows')
        .asFunction();

    _mayaFocusWindow = _lib
        .lookup<NativeFunction<MayaFocusWindowNative>>('maya_focus_window')
        .asFunction();

    _mayaMinimizeWindow = _lib
        .lookup<NativeFunction<MayaMinimizeWindowNative>>(
            'maya_minimize_window')
        .asFunction();

    _mayaMaximizeWindow = _lib
        .lookup<NativeFunction<MayaMaximizeWindowNative>>(
            'maya_maximize_window')
        .asFunction();

    _mayaCloseWindow = _lib
        .lookup<NativeFunction<MayaCloseWindowNative>>('maya_close_window')
        .asFunction();

    _mayaGetRunningProcesses = _lib
        .lookup<NativeFunction<MayaGetRunningProcessesNative>>(
            'maya_get_running_processes')
        .asFunction();

    _mayaGetVolume = _lib
        .lookup<NativeFunction<MayaGetVolumeNative>>('maya_get_volume')
        .asFunction();

    _mayaSetVolume = _lib
        .lookup<NativeFunction<MayaSetVolumeNative>>('maya_set_volume')
        .asFunction();

    _mayaGetSystemInfo = _lib
        .lookup<NativeFunction<MayaGetSystemInfoNative>>('maya_get_system_info')
        .asFunction();
  }

  // ── Helper Methods ─────────────────────────────────────────────────────────

  /// Free a string returned from native code
  void _freeString(Pointer<Utf8> ptr) {
    if (ptr.address != 0) {
      _mayaStringFree(ptr);
    }
  }

  /// Convert native string to Dart string and free the native memory
  String _toDartString(Pointer<Utf8> ptr) {
    if (ptr.address == 0) return '';
    final result = ptr.toDartString();
    _freeString(ptr);
    return result;
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Get health status from native core
  /// Returns: `{"status":"ok","service":"maya_core","version":"0.1.0"}`
  String health() {
    final result = _mayaHealth();
    return _toDartString(result);
  }

  /// Echo test function
  /// Returns: `{"echo":"<input>"}`
  String echo(String input) {
    final inputPtr = input.toNativeUtf8();
    final result = _mayaEcho(inputPtr);
    calloc.free(inputPtr);
    return _toDartString(result);
  }

  /// Type text into the currently focused window (voice typing)
  /// Uses SendInput with KEYEVENTF_UNICODE for universal compatibility
  /// Returns: true on success
  bool typeText(String text) {
    final textPtr = text.toNativeUtf8();
    final result = _mayaTypeText(textPtr);
    calloc.free(textPtr);
    return result == 1;
  }

  /// Get the title of the currently focused window
  String getFocusedWindow() {
    final result = _mayaGetFocusedWindow();
    return _toDartString(result);
  }

  // ── Clipboard API ──────────────────────────────────────────────────────────

  /// Start the clipboard listener in background thread
  bool startListener() {
    return _mayaStartListener() == 1;
  }

  /// Stop the clipboard listener
  bool stopListener() {
    return _mayaStopListener() == 1;
  }

  /// Check if listener is running
  bool isListenerRunning() {
    return _mayaListenerStatus() == 1;
  }

  /// Get latest clipboard items
  /// Returns JSON array of clipboard entries
  String getLatestItems(int limit) {
    final result = _mayaGetLatestItems(limit);
    return _toDartString(result);
  }

  /// Clear clipboard history
  void clearHistory() {
    _mayaClearHistory();
  }

  /// Process text and get metadata
  /// Returns: `{"content":"...","type":"...","category":"...","is_sensitive":...,"char_count":...}`
  String processText(String input) {
    final inputPtr = input.toNativeUtf8();
    final result = _mayaProcessText(inputPtr);
    calloc.free(inputPtr);
    return _toDartString(result);
  }

  // ── Database API ───────────────────────────────────────────────────────────

  /// Initialize SQLite database
  /// Pass null for in-memory database
  bool initDatabase(String? path) {
    if (path == null) {
      return _mayaDbInit(Pointer<Utf8>.fromAddress(0)) == 1;
    }
    final pathPtr = path.toNativeUtf8();
    final result = _mayaDbInit(pathPtr);
    calloc.free(pathPtr);
    return result == 1;
  }

  /// Add entry to database
  /// jsonEntry: `{"content":"...","content_type":"...","category":"...","is_sensitive":...,"char_count":...,"source":"...","timestamp_ms":...}`
  /// Returns: row id or 0 on failure
  int dbAdd(String jsonEntry) {
    final entryPtr = jsonEntry.toNativeUtf8();
    final result = _mayaDbAdd(entryPtr);
    calloc.free(entryPtr);
    return result;
  }

  /// Query database
  /// Returns JSON array of entries
  String dbQuery(int limit, {String? search}) {
    final searchPtr = search?.toNativeUtf8() ?? Pointer<Utf8>.fromAddress(0);
    final result = _mayaDbGet(limit, searchPtr);
    if (searchPtr.address != 0) {
      calloc.free(searchPtr);
    }
    return _toDartString(result);
  }

  /// Clear all database entries
  /// Returns the number of deleted rows (or -1 on failure)
  int dbClear() {
    return _mayaDbClear();
  }

  /// Get total entry count
  int dbCount() {
    try {
      final decoded = jsonDecode(dbQuery(100000));
      if (decoded is List) {
        return decoded.length;
      }
    } catch (_) {
      // Keep API stable by returning 0 when count cannot be inferred.
    }
    return 0;
  }

  // ── Hotkey API ─────────────────────────────────────────────────────────────

  /// Start global hotkey listener
  /// Hotkeys: Ctrl+Space (ShowMaya), Ctrl+Shift+V (QuickPaste), Ctrl+Shift+R (VoiceInput), Ctrl+Alt+A (AIAssist)
  bool startHotkey() {
    return _mayaStartHotkey() == 1;
  }

  /// Stop global hotkey listener
  bool stopHotkey() {
    return _mayaStopHotkey() == 1;
  }

  /// Check if hotkey service is running
  bool isHotkeyRunning() {
    return _mayaHotkeyStatus() == 1;
  }

  /// Pop next pending hotkey event
  /// Returns: `show_maya|quick_paste|voice_input|ai_assist` or empty
  String popHotkey() {
    final result = _mayaPopHotkey();
    return _toDartString(result);
  }

  // ── OS Control API ─────────────────────────────────────────────────────────

  /// Launch an application
  /// Returns: `{"ok":true,"pid":1234}` or `{"ok":false,"error":"..."}`
  String launchApp(String exePath, {List<String>? args}) {
    final pathPtr = exePath.toNativeUtf8();
    final argsJson = jsonEncode(args ?? const <String>[]);
    final argsPtr = argsJson.toNativeUtf8();
    final result = _mayaLaunchApp(pathPtr, argsPtr);
    calloc.free(pathPtr);
    calloc.free(argsPtr);
    return _toDartString(result);
  }

  /// Kill a process by name or PID
  /// Returns: `{"ok":true,"killed":1}` or error
  String killProcess(String nameOrPid) {
    final ptr = nameOrPid.toNativeUtf8();
    final result = _mayaKillProcess(ptr);
    calloc.free(ptr);
    return _toDartString(result);
  }

  /// Run a shell command and return output
  /// Returns: `{"ok":true,"stdout":"...","stderr":"..."}` or error
  String runCommand(String cmd) {
    final cmdPtr = cmd.toNativeUtf8();
    final result = _mayaRunCommand(cmdPtr);
    calloc.free(cmdPtr);
    return _toDartString(result);
  }

  /// List all open windows
  /// Returns: JSON array of window info
  String listWindows() {
    final result = _mayaListWindows();
    return _toDartString(result);
  }

  /// Focus a window by title (partial match)
  /// Returns JSON: `{"ok":true}` or `{"ok":false,"error":"..."}`
  String focusWindow(String title) {
    final ptr = title.toNativeUtf8();
    final result = _mayaFocusWindow(ptr);
    calloc.free(ptr);
    return _toDartString(result);
  }

  /// Minimize a window by title
  /// Returns JSON: `{"ok":true}` or `{"ok":false,"error":"..."}`
  String minimizeWindow(String title) {
    final ptr = title.toNativeUtf8();
    final result = _mayaMinimizeWindow(ptr);
    calloc.free(ptr);
    return _toDartString(result);
  }

  /// Maximize a window by title
  /// Returns JSON: `{"ok":true}` or `{"ok":false,"error":"..."}`
  String maximizeWindow(String title) {
    final ptr = title.toNativeUtf8();
    final result = _mayaMaximizeWindow(ptr);
    calloc.free(ptr);
    return _toDartString(result);
  }

  /// Close a window by title
  /// Returns JSON: `{"ok":true}` or `{"ok":false,"error":"..."}`
  String closeWindow(String title) {
    final ptr = title.toNativeUtf8();
    final result = _mayaCloseWindow(ptr);
    calloc.free(ptr);
    return _toDartString(result);
  }

  /// Get list of running processes
  /// Returns: JSON array of process info
  String getRunningProcesses() {
    final result = _mayaGetRunningProcesses();
    return _toDartString(result);
  }

  /// Get system volume
  /// Returns JSON: `{"ok":true,"volume":75}` or error
  String getVolume() {
    final result = _mayaGetVolume();
    return _toDartString(result);
  }

  /// Set system volume (0-100)
  /// Returns JSON: `{"ok":true}` or `{"ok":false,"error":"..."}`
  String setVolume(int level) {
    final result = _mayaSetVolume(level.clamp(0, 100));
    return _toDartString(result);
  }

  /// Get system info
  /// Returns: JSON with os, arch, cpu_count, total_memory_mb, etc.
  String getSystemInfo() {
    final result = _mayaGetSystemInfo();
    return _toDartString(result);
  }
}

// ── Singleton Instance ───────────────────────────────────────────────────────

/// Global singleton instance of NativeBridge
final nativeBridge = NativeBridge();
