/// R1–R7 FFI bridge to maya_core native library.
library;

import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ffi/ffi.dart';

// ── Native type aliases ───────────────────────────────────────────────────────

typedef _ReturnStrNative = ffi.Pointer<Utf8> Function();
typedef _ReturnStrDart = ffi.Pointer<Utf8> Function();

typedef _EchoNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _EchoDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _ProcessTextNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _ProcessTextDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _ReturnU8Native = ffi.Uint8 Function();
typedef _ReturnU8Dart = int Function();

typedef _GetItemsNative = ffi.Pointer<Utf8> Function(ffi.Uint32);
typedef _GetItemsDart = ffi.Pointer<Utf8> Function(int);

typedef _StringFreeNative = ffi.Void Function(ffi.Pointer<Utf8>);
typedef _StringFreeDart = void Function(ffi.Pointer<Utf8>);

typedef _TypeTextNative = ffi.Uint8 Function(ffi.Pointer<Utf8>);
typedef _TypeTextDart = int Function(ffi.Pointer<Utf8>);

typedef _DbInitNative = ffi.Uint8 Function(ffi.Pointer<Utf8>);
typedef _DbInitDart = int Function(ffi.Pointer<Utf8>);

typedef _DbAddNative = ffi.Int64 Function(ffi.Pointer<Utf8>);
typedef _DbAddDart = int Function(ffi.Pointer<Utf8>);

typedef _DbGetNative = ffi.Pointer<Utf8> Function(
    ffi.Uint32, ffi.Pointer<Utf8>);
typedef _DbGetDart = ffi.Pointer<Utf8> Function(int, ffi.Pointer<Utf8>);

typedef _DbClearNative = ffi.Int64 Function();
typedef _DbClearDart = int Function();

// R7: OS Control
typedef _StrStrNative = ffi.Pointer<Utf8> Function(
    ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);
typedef _StrStrDart = ffi.Pointer<Utf8> Function(
    ffi.Pointer<Utf8>, ffi.Pointer<Utf8>);

typedef _StrArgNative = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);
typedef _StrArgDart = ffi.Pointer<Utf8> Function(ffi.Pointer<Utf8>);

typedef _SetVolumeNative = ffi.Pointer<Utf8> Function(ffi.Uint8);
typedef _SetVolumeDart = ffi.Pointer<Utf8> Function(int);

typedef _CreateRustWindowNative = ffi.Int32 Function();
typedef _CreateRustWindowDart = int Function();

// ── Bridge ────────────────────────────────────────────────────────────────────

class RustBridge {
  const RustBridge._();

  static ffi.DynamicLibrary? _lib;

  // R1
  static _ReturnStrDart? _health;
  static _EchoDart? _echo;
  static _StringFreeDart? _stringFree;

  // R2
  static _ReturnU8Dart? _startListener;
  static _ReturnU8Dart? _stopListener;
  static _ReturnU8Dart? _listenerStatus;
  static _GetItemsDart? _getLatestItems;

  // R3
  static _ProcessTextDart? _processText;

  // R4
  static _DbInitDart? _dbInit;
  static _DbAddDart? _dbAdd;
  static _DbGetDart? _dbGet;
  static _DbClearDart? _dbClear;

  // R5
  static _ReturnU8Dart? _hotkeyStart;
  static _ReturnU8Dart? _hotkeyStop;
  static _ReturnU8Dart? _hotkeyStatus;
  static _ReturnStrDart? _hotkeyPoll;

  // Voice typing (Phase V3)
  static _TypeTextDart? _typeText;
  static _ReturnStrDart? _getFocusedWindow;

  // R7: OS Control
  static _StrStrDart? _launchApp;
  static _StrArgDart? _killProcess;
  static _StrArgDart? _runCommand;
  static _ReturnStrDart? _listWindows;
  static _StrArgDart? _focusWindow;
  static _StrArgDart? _minimizeWindow;
  static _StrArgDart? _maximizeWindow;
  static _StrArgDart? _closeWindow;
  static _ReturnStrDart? _getRunningProcesses;
  static _ReturnStrDart? _getVolume;
  static _SetVolumeDart? _setVolume;
  static _ReturnStrDart? _getSystemInfo;
  static _CreateRustWindowDart? _createRustWindow;

  static bool get isConfigured => _lib != null;

  /// Get the loaded dynamic library instance.
  /// Only available after successful initialization.
  static ffi.DynamicLibrary? get library => _lib;

  /// Get bridge initialization status for debugging.
  /// Returns a map with status info.
  static Map<String, dynamic> getInitStatus() {
    final configured = isConfigured;
    if (!configured) {
      // Try to initialize and capture the result
      final success = initialize();
      return {
        'configured': success,
        'message': success
            ? 'Bridge initialized successfully'
            : 'Failed to initialize bridge. Check debug logs for DLL loading errors.',
        'libraries_tried': _getLibraryPathCandidates(),
      };
    }
    return {
      'configured': true,
      'message': 'Bridge is ready',
    };
  }

  /// Load the native library and bind all symbols.
  /// Pass [explicitPath] to override the default search path.
  static bool initialize({String? explicitPath}) {
    if (_lib != null) return true;

    try {
      final candidates =
          explicitPath != null ? [explicitPath] : _getLibraryPathCandidates();

      if (candidates.isEmpty) {
        debugPrint('RustBridge: No library path candidates available');
        return false;
      }

      // Try each candidate path and only accept it after all symbols bind.
      dynamic lastError;
      for (final path in candidates) {
        try {
          debugPrint('RustBridge: Trying to load DLL from: $path');
          final lib = ffi.DynamicLibrary.open(path);
          if (!_bindLibrary(lib)) {
            lastError = 'Symbol lookup failed for $path';
            continue;
          }

          _lib = lib;
          debugPrint('RustBridge: Successfully loaded DLL from: $path');
          break; // Success, exit loop
        } catch (e) {
          debugPrint('RustBridge: Failed to load from $path: $e');
          lastError = e;
          _lib = null;
          continue; // Try next candidate
        }
      }

      if (_lib == null) {
        debugPrint(
            'RustBridge: Failed to load library from any candidate. Last error: $lastError');
        return false;
      }

      return true;
    } catch (e) {
      debugPrint('RustBridge: Symbol lookup error: $e');
      _lib = null;
      return false;
    }
  }

  static bool _bindLibrary(ffi.DynamicLibrary lib) {
    try {
      // R1
      _health =
          lib.lookupFunction<_ReturnStrNative, _ReturnStrDart>('maya_health');
      _echo = lib.lookupFunction<_EchoNative, _EchoDart>('maya_echo');
      _stringFree = lib.lookupFunction<_StringFreeNative, _StringFreeDart>(
          'maya_string_free');

      // R2
      _startListener = lib.lookupFunction<_ReturnU8Native, _ReturnU8Dart>(
          'maya_start_listener');
      _stopListener = lib
          .lookupFunction<_ReturnU8Native, _ReturnU8Dart>('maya_stop_listener');
      _listenerStatus = lib.lookupFunction<_ReturnU8Native, _ReturnU8Dart>(
          'maya_listener_status');
      _getLatestItems = lib.lookupFunction<_GetItemsNative, _GetItemsDart>(
          'maya_get_latest_items');

      // R3
      _processText = lib.lookupFunction<_ProcessTextNative, _ProcessTextDart>(
          'maya_process_text');

      // R4
      _dbInit = lib.lookupFunction<_DbInitNative, _DbInitDart>('maya_db_init');
      _dbAdd = lib.lookupFunction<_DbAddNative, _DbAddDart>('maya_db_add');
      _dbGet = lib.lookupFunction<_DbGetNative, _DbGetDart>('maya_db_get');
      _dbClear =
          lib.lookupFunction<_DbClearNative, _DbClearDart>('maya_db_clear');

      // R5
      _hotkeyStart = lib
          .lookupFunction<_ReturnU8Native, _ReturnU8Dart>('maya_hotkey_start');
      _hotkeyStop = lib
          .lookupFunction<_ReturnU8Native, _ReturnU8Dart>('maya_hotkey_stop');
      _hotkeyStatus = lib
          .lookupFunction<_ReturnU8Native, _ReturnU8Dart>('maya_hotkey_status');
      _hotkeyPoll = lib
          .lookupFunction<_ReturnStrNative, _ReturnStrDart>('maya_hotkey_poll');

      // Voice typing
      _typeText =
          lib.lookupFunction<_TypeTextNative, _TypeTextDart>('maya_type_text');
      _getFocusedWindow = lib.lookupFunction<_ReturnStrNative, _ReturnStrDart>(
          'maya_get_focused_window');

      // R7: OS Control
      _launchApp =
          lib.lookupFunction<_StrStrNative, _StrStrDart>('maya_launch_app');
      _killProcess =
          lib.lookupFunction<_StrArgNative, _StrArgDart>('maya_kill_process');
      _runCommand =
          lib.lookupFunction<_StrArgNative, _StrArgDart>('maya_run_command');
      _listWindows = lib.lookupFunction<_ReturnStrNative, _ReturnStrDart>(
          'maya_list_windows');
      _focusWindow =
          lib.lookupFunction<_StrArgNative, _StrArgDart>('maya_focus_window');
      _minimizeWindow = lib
          .lookupFunction<_StrArgNative, _StrArgDart>('maya_minimize_window');
      _maximizeWindow = lib
          .lookupFunction<_StrArgNative, _StrArgDart>('maya_maximize_window');
      _closeWindow =
          lib.lookupFunction<_StrArgNative, _StrArgDart>('maya_close_window');
      _getRunningProcesses =
          lib.lookupFunction<_ReturnStrNative, _ReturnStrDart>(
              'maya_get_running_processes');
      _getVolume = lib
          .lookupFunction<_ReturnStrNative, _ReturnStrDart>('maya_get_volume');
      _setVolume = lib
          .lookupFunction<_SetVolumeNative, _SetVolumeDart>('maya_set_volume');
      _getSystemInfo = lib.lookupFunction<_ReturnStrNative, _ReturnStrDart>(
          'maya_get_system_info');
      _createRustWindow =
          lib.lookupFunction<_CreateRustWindowNative, _CreateRustWindowDart>(
              'create_rust_window');

      return true;
    } catch (e) {
      debugPrint('RustBridge: Symbol lookup error while binding DLL: $e');
      return false;
    }
  }

  // ── R1: Basic bridge ────────────────────────────────────────────────────────

  /// Returns health JSON from the native library.
  static Map<String, dynamic> health() {
    _ensure();
    final ptr = _health!();
    return _readJson(ptr);
  }

  /// Echo roundtrip — returns `{"echo": input}`.
  static Map<String, dynamic> echo(String input) {
    _ensure();
    final ptr = using((arena) {
      final cInput = input.toNativeUtf8(allocator: arena);
      return _echo!(cInput);
    });
    return _readJson(ptr);
  }

  // ── R2: Clipboard listener ──────────────────────────────────────────────────

  static bool startListener() {
    _ensure();
    return _startListener!() != 0;
  }

  static bool stopListener() {
    _ensure();
    return _stopListener!() != 0;
  }

  static bool get listenerRunning {
    _ensure();
    return _listenerStatus!() != 0;
  }

  /// Returns the latest [limit] clipboard entries as a decoded JSON list.
  static List<Map<String, dynamic>> getLatestItems({int limit = 50}) {
    _ensure();
    final ptr = _getLatestItems!(limit);
    final raw = _readString(ptr);
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.cast<Map<String, dynamic>>();
    }
    return const [];
  }

  // ── R3: Text processing ─────────────────────────────────────────────────────

  /// Process raw clipboard text and return enriched metadata.
  static Map<String, dynamic> processText(String text) {
    _ensure();
    final ptr = using((arena) {
      final cText = text.toNativeUtf8(allocator: arena);
      return _processText!(cText);
    });
    return _readJson(ptr);
  }

  // ── R4: Storage ─────────────────────────────────────────────────────────────

  /// Initialise the SQLite database. Pass null to use in-memory DB.
  static bool dbInit({String? path}) {
    _ensure();
    if (path == null) {
      return _dbInit!(ffi.nullptr.cast()) != 0;
    }
    return using((arena) {
      final cPath = path.toNativeUtf8(allocator: arena);
      return _dbInit!(cPath) != 0;
    });
  }

  /// Persist a clipboard entry. [entry] must contain at least `content`.
  /// Returns the new row id, or 0 on failure.
  static int dbAdd(Map<String, dynamic> entry) {
    _ensure();
    final json = jsonEncode(entry);
    return using((arena) {
      final cJson = json.toNativeUtf8(allocator: arena);
      return _dbAdd!(cJson);
    });
  }

  /// Query clipboard history. [search] filters by content substring.
  static List<Map<String, dynamic>> dbGet({int limit = 100, String? search}) {
    _ensure();
    final ptr = using((arena) {
      final cSearch = search != null
          ? search.toNativeUtf8(allocator: arena)
          : ffi.nullptr.cast<Utf8>();
      return _dbGet!(limit, cSearch);
    });
    final raw = _readString(ptr);
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.cast<Map<String, dynamic>>();
    }
    return const [];
  }

  /// Clear all clipboard history from SQLite. Returns deleted row count.
  static int dbClear() {
    _ensure();
    return _dbClear!();
  }

  // ── R5: Hotkeys ─────────────────────────────────────────────────────────────

  static bool startHotkeyService() {
    _ensure();
    return _hotkeyStart!() != 0;
  }

  static bool stopHotkeyService() {
    _ensure();
    return _hotkeyStop!() != 0;
  }

  static bool get hotkeyServiceRunning {
    _ensure();
    return _hotkeyStatus!() != 0;
  }

  /// Poll for the next pending hotkey event.
  /// Returns the action name (e.g. `"show_maya"`) or null if none pending.
  static String? pollHotkey() {
    _ensure();
    final ptr = _hotkeyPoll!();
    final s = _readString(ptr);
    return s.isEmpty ? null : s;
  }

  // ── Voice typing (Phase V3) ─────────────────────────────────────────────────

  /// Inject [text] into the currently focused window via Win32 SendInput.
  /// Returns true on success.
  static bool typeText(String text) {
    _ensure();
    return using((arena) {
      final cText = text.toNativeUtf8(allocator: arena);
      return _typeText!(cText) != 0;
    });
  }

  /// Returns the title of the currently focused window.
  static String getFocusedWindow() {
    _ensure();
    final ptr = _getFocusedWindow!();
    return _readString(ptr);
  }

  // ── R7: OS Control ──────────────────────────────────────────────────────────

  /// Launch an app by path/name. [args] is an optional list of arguments.
  /// Returns `{"ok":true,"pid":1234}` or `{"ok":false,"error":"..."}`.
  static Map<String, dynamic> launchApp(String exePath,
      {List<String> args = const []}) {
    _ensure();
    final ptr = using((arena) {
      final cPath = exePath.toNativeUtf8(allocator: arena);
      final cArgs = jsonEncode(args).toNativeUtf8(allocator: arena);
      return _launchApp!(cPath, cArgs);
    });
    return _readJson(ptr);
  }

  /// Kill a process by name (e.g. "notepad.exe") or numeric PID string.
  static Map<String, dynamic> killProcess(String nameOrPid) {
    _ensure();
    final ptr = using((arena) {
      return _killProcess!(nameOrPid.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// Run a shell command and return `{ok, exit_code, stdout, stderr}`.
  static Map<String, dynamic> runCommand(String command) {
    _ensure();
    final ptr = using((arena) {
      return _runCommand!(command.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// List all visible top-level windows.
  /// Returns a list of `{title, pid, hwnd}` maps.
  static List<Map<String, dynamic>> listWindows() {
    _ensure();
    final ptr = _listWindows!();
    final raw = _readString(ptr);
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded.cast<Map<String, dynamic>>();
    return const [];
  }

  /// Bring a window whose title contains [titleSubstr] to the foreground.
  static Map<String, dynamic> focusWindow(String titleSubstr) {
    _ensure();
    final ptr = using((arena) {
      return _focusWindow!(titleSubstr.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// Minimize a window by title substring.
  static Map<String, dynamic> minimizeWindow(String titleSubstr) {
    _ensure();
    final ptr = using((arena) {
      return _minimizeWindow!(titleSubstr.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// Maximize a window by title substring.
  static Map<String, dynamic> maximizeWindow(String titleSubstr) {
    _ensure();
    final ptr = using((arena) {
      return _maximizeWindow!(titleSubstr.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// Close a window by title substring (sends WM_CLOSE).
  static Map<String, dynamic> closeWindow(String titleSubstr) {
    _ensure();
    final ptr = using((arena) {
      return _closeWindow!(titleSubstr.toNativeUtf8(allocator: arena));
    });
    return _readJson(ptr);
  }

  /// List all running processes as `{pid, name, threads}` maps.
  static List<Map<String, dynamic>> getRunningProcesses() {
    _ensure();
    final ptr = _getRunningProcesses!();
    final raw = _readString(ptr);
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded.cast<Map<String, dynamic>>();
    return const [];
  }

  /// Get system master volume (0–100). Returns `{ok, volume}`.
  static Map<String, dynamic> getVolume() {
    _ensure();
    return _readJson(_getVolume!());
  }

  /// Set system master volume (0–100). Returns `{ok}` or error.
  static Map<String, dynamic> setVolume(int level) {
    _ensure();
    return _readJson(_setVolume!(level.clamp(0, 100)));
  }

  /// Returns system info: `{os, os_version, arch, cpu_cores, total_ram_mb, disk_free_gb}`.
  static Map<String, dynamic> getSystemInfo() {
    _ensure();
    return _readJson(_getSystemInfo!());
  }

  /// Open the dedicated native Rust keyboard window.
  /// Returns 0 on success.
  static int createRustWindow() {
    _ensure();
    return _createRustWindow!();
  }

  // ── Internals ───────────────────────────────────────────────────────────────

  static void _ensure() {
    if (!isConfigured && !initialize()) {
      throw StateError(
        'RustBridge not initialised. Could not load maya_core dynamic library.',
      );
    }
  }

  static String _readString(ffi.Pointer<Utf8> ptr) {
    try {
      return ptr.toDartString();
    } finally {
      _stringFree!(ptr);
    }
  }

  static Map<String, dynamic> _readJson(ffi.Pointer<Utf8> ptr) {
    final raw = _readString(ptr);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {'raw': raw};
  }

  static List<String> _getLibraryPathCandidates() {
    final candidates = <String>[];

    if (Platform.isWindows) {
      // Try bundled asset path first
      candidates.add('assets/native/maya_core.dll');
      // Try relative paths from different working directories
      candidates.add('apps/maya_core/target/release/maya_core.dll');
      candidates.add('../target/release/maya_core.dll');
      candidates.add('maya_core.dll');
      candidates.add('build/windows/runner/Release/maya_core.dll');
      // Try absolute executable directory
      try {
        final exePath = Platform.resolvedExecutable;
        final exeDir = File(exePath).parent.path;
        candidates.add('$exeDir/maya_core.dll');
        // When packaged, Flutter places assets under a data/flutter_assets
        // directory next to the executable. Also try that location.
        candidates
            .add('$exeDir/data/flutter_assets/assets/native/maya_core.dll');
        // Some build setups place the flutter assets in a sibling 'data' folder.
        candidates
            .add('$exeDir/../data/flutter_assets/assets/native/maya_core.dll');
      } catch (_) {}
    } else if (Platform.isMacOS) {
      candidates.add('assets/native/libmaya_core.dylib');
      candidates.add('apps/maya_core/target/release/libmaya_core.dylib');
      candidates.add('../target/release/libmaya_core.dylib');
      candidates.add('libmaya_core.dylib');
    } else if (Platform.isLinux) {
      candidates.add('assets/native/libmaya_core.so');
      candidates.add('apps/maya_core/target/release/libmaya_core.so');
      candidates.add('../target/release/libmaya_core.so');
      candidates.add('libmaya_core.so');
    }

    return candidates;
  }
}
