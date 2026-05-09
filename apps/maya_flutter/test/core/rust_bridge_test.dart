/// R1–R5 Flutter-side unit tests for the RustBridge FFI layer.
///
/// These tests verify the Dart binding logic without requiring the compiled
/// native library (the bridge gracefully returns false when the .dll is absent).
/// Full integration tests require a built maya_core.dll in the release path.
import 'package:flutter_test/flutter_test.dart';
import 'package:maya_flutter/core/native/rust_bridge.dart';

void main() {
  group('RustBridge — library loading', () {
    test('initialize returns false when library is not present', () {
      // In CI / unit-test context the .dll is not built yet.
      final result = RustBridge.initialize(
        explicitPath: 'nonexistent/path/maya_core.dll',
      );
      expect(result, isFalse);
      expect(RustBridge.isConfigured, isFalse);
    });

    test('calling health without init throws StateError', () {
      expect(() => RustBridge.health(), throwsStateError);
    });

    test('calling echo without init throws StateError', () {
      expect(() => RustBridge.echo('hello'), throwsStateError);
    });
  });

  group('RustBridge — integration (requires built .dll)', () {
    // These tests are skipped automatically when the library is absent.
    setUp(() {
      if (!RustBridge.initialize()) {
        // Library not available — tests in this group will be skipped.
      }
    });

    test('health returns ok status', () {
      if (!RustBridge.isConfigured) return;
      final result = RustBridge.health();
      expect(result['status'], equals('ok'));
      expect(result['service'], equals('maya_core'));
    });

    test('echo roundtrip returns input', () {
      if (!RustBridge.isConfigured) return;
      final result = RustBridge.echo('hello from flutter');
      expect(result['echo'], equals('hello from flutter'));
    });

    test('processText detects URL type', () {
      if (!RustBridge.isConfigured) return;
      final result = RustBridge.processText('https://example.com');
      expect(result['type'], equals('url'));
      expect(result['category'], equals('Work'));
    });

    test('processText detects sensitive content', () {
      if (!RustBridge.isConfigured) return;
      final result = RustBridge.processText('my password is hunter2');
      expect(result['is_sensitive'], isTrue);
    });

    test('listener start/stop', () {
      if (!RustBridge.isConfigured) return;
      expect(RustBridge.startListener(), isTrue);
      expect(RustBridge.listenerRunning, isTrue);
      expect(RustBridge.stopListener(), isTrue);
      expect(RustBridge.listenerRunning, isFalse);
    });

    test('db init and CRUD', () {
      if (!RustBridge.isConfigured) return;
      expect(RustBridge.dbInit(), isTrue); // in-memory
      final id = RustBridge.dbAdd({'content': 'test entry', 'source': 'test'});
      expect(id, greaterThan(0));
      final rows = RustBridge.dbGet(limit: 10);
      expect(rows.any((r) => r['content'] == 'test entry'), isTrue);
      final deleted = RustBridge.dbClear();
      expect(deleted, greaterThanOrEqualTo(0));
    });

    test('hotkey service start/stop', () {
      if (!RustBridge.isConfigured) return;
      expect(RustBridge.startHotkeyService(), isTrue);
      expect(RustBridge.hotkeyServiceRunning, isTrue);
      expect(RustBridge.pollHotkey(), isNull); // no events yet
      expect(RustBridge.stopHotkeyService(), isTrue);
    });
  });
}
