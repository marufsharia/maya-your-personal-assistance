import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

export '../core/native/rust_bridge.dart';

DynamicLibrary? _dylib;
DynamicLibrary? _windowDylib;
String? _loadedPath;
String? _windowLoadedPath;
String? _loadError;
String? _windowLoadError;

/// Attempts to load the Rust window DLL from multiple fallback locations.
/// Returns true if successful, false otherwise. Call this before using the API.
bool initializeRustBridge() {
  if (_dylib != null) {
    return true; // Already loaded
  }

  if (!Platform.isWindows) {
    _loadError = 'Rust window DLL is only supported on Windows';
    debugPrint('[RustBridge] $_loadError');
    return false;
  }

  final candidates = <String>[
    // Prefer the rebuilt Rust core DLL from the workspace first.
    '${Directory.current.path}\\..\\maya_core\\target\\debug\\maya_core.dll',
    '${Directory.current.path}\\..\\maya_core\\target\\release\\maya_core.dll',
    '${Directory.current.path}\\..\\build\\windows\\runner\\Debug\\maya_core.dll',
    '${Directory.current.path}\\..\\build\\windows\\runner\\Release\\maya_core.dll',
    // Asset bundle remains as a fallback if the workspace build output is not present.
    'assets/native/maya_core.dll',
    '${Directory.current.path}\\assets\\native\\maya_core.dll',
  ];

  final existingCandidates = <String>[];
  for (final candidate in candidates) {
    if (candidate.contains('assets/native/maya_core.dll')) {
      existingCandidates.add(candidate);
      continue;
    }
    final file = File(candidate);
    if (file.existsSync()) {
      existingCandidates.add(candidate);
    }
  }

  final pathsToTry =
      existingCandidates.isNotEmpty ? existingCandidates : candidates;

  debugPrint(
      '[RustBridge] Attempting to load from ${pathsToTry.length} candidate locations...');

  for (final candidate in pathsToTry) {
    try {
      debugPrint('[RustBridge] Trying: $candidate');
      _dylib = DynamicLibrary.open(candidate);
      _loadedPath = candidate;
      debugPrint('[RustBridge] Successfully loaded from: $candidate');
      return true;
    } catch (e) {
      debugPrint('[RustBridge] Failed to load from $candidate: $e');
      _dylib = null;
    }
  }

  _loadError = 'Could not load maya_core.dll from any candidate location';
  debugPrint('[RustBridge] $_loadError');
  debugPrint('[RustBridge] Tried: ${pathsToTry.join(', ')}');
  return false;
}

/// Get status info for debugging.
Map<String, dynamic> getRustBridgeStatus() {
  return {
    'initialized': _dylib != null,
    'loadedPath': _loadedPath,
    'error': _loadError,
    'windowInitialized': _windowDylib != null,
    'windowLoadedPath': _windowLoadedPath,
    'windowError': _windowLoadError,
  };
}

bool initializeRustWindowBridge() {
  if (_windowDylib != null) {
    return true;
  }

  if (!Platform.isWindows) {
    _windowLoadError = 'Rust window DLL is only supported on Windows';
    debugPrint('[RustBridge] $_windowLoadError');
    return false;
  }

  if (_dylib == null && !initializeRustBridge()) {
    _windowLoadError =
        'Could not initialize core bridge, so the Rust window bridge cannot start.';
    return false;
  }

  _windowDylib = _dylib;
  _windowLoadedPath = _loadedPath;
  _windowLoadError = null;
  debugPrint(
      '[RustBridge] Rust window bridge bound to core DLL: ${_windowLoadedPath ?? 'unknown'}');
  return true;
}

// ──────────────────────────────────────────────────────────────────────────────

typedef _create_fn = Int32 Function();
typedef _Create = int Function();

typedef _send_bytes_native = Int32 Function(Pointer<Uint8>, IntPtr);
typedef _send_bytes_dart = int Function(Pointer<Uint8>, int);

typedef _send_c_native = Int32 Function(Pointer<Utf8>);
typedef _send_c_dart = int Function(Pointer<Utf8>);

late _Create _createRustWindow;
late _send_bytes_dart _sendDataBytes;
late _send_c_dart _sendData;

void _ensureLoaded() {
  if (_dylib == null) {
    throw StateError(
      'RustBridge not initialized. Call initializeRustBridge() first. '
      'Error: $_loadError',
    );
  }
}

void _bindFunctions() {
  _ensureLoaded();
  final dylib = _windowDylib ?? _dylib;
  _createRustWindow =
      dylib!.lookupFunction<_create_fn, _Create>('create_rust_window');
  _sendDataBytes = dylib
      .lookupFunction<_send_bytes_native, _send_bytes_dart>('send_data_bytes');
  _sendData = dylib.lookupFunction<_send_c_native, _send_c_dart>('send_data');
}

// ──────────────────────────────────────────────────────────────────────────────

/// Create a native Rust window in a background thread.
/// Returns 0 on success, < 0 on error.
int createRustWindow() {
  if (!initializeRustWindowBridge()) {
    throw StateError(
      'Rust window bridge not initialised. Could not load maya_rust_window.dll. '
      'Error: $_windowLoadError',
    );
  }
  _bindFunctions();
  return _createRustWindow();
}

/// Send UTF-8 text to the Rust window using safe memory-managed copy.
/// This copies the text into a Vec<u8> on the Rust side and posts a message;
/// the window thread takes ownership and frees the memory.
/// Safe for arbitrary payload sizes (limited by process memory).
/// Returns 0 on success, < 0 on error.
int sendToRust(String s) {
  if (!initializeRustWindowBridge()) {
    throw StateError(
      'Rust window bridge not initialised. Could not load maya_rust_window.dll. '
      'Error: $_windowLoadError',
    );
  }
  _bindFunctions();
  final bytes = s.codeUnits;
  final len = bytes.length;
  final ptr = calloc<Uint8>(len);
  final typed = ptr.asTypedList(len);
  typed.setAll(0, bytes);
  try {
    return _sendDataBytes(ptr, len);
  } finally {
    calloc.free(ptr);
  }
}

/// Send using legacy C string interface (backwards compatibility).
/// Prefer sendToRust() for better safety.
int sendToRustLegacy(String s) {
  if (!initializeRustWindowBridge()) {
    throw StateError(
      'Rust window bridge not initialised. Could not load maya_rust_window.dll. '
      'Error: $_windowLoadError',
    );
  }
  _bindFunctions();
  final ptr = s.toNativeUtf8();
  try {
    return _sendData(ptr);
  } finally {
    calloc.free(ptr);
  }
}
