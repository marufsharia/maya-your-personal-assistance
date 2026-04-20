import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:maya_shared/plugin.dart';

import '../plugin_registry.dart';

typedef PluginRegistrar = void Function(String pluginId);

enum PluginHealthStatus {
  unknown,
  healthy,
  degraded,
  unhealthy,
}

class PluginHealthCheck {
  const PluginHealthCheck({
    required this.status,
    required this.message,
    required this.checkedAt,
  });

  final PluginHealthStatus status;
  final String message;
  final DateTime checkedAt;
}

class PluginRuntimeLogEvent {
  const PluginRuntimeLogEvent({
    required this.timestamp,
    required this.action,
    required this.detail,
    this.pluginId,
  });

  final DateTime timestamp;
  final String action;
  final String detail;
  final String? pluginId;
}

class PluginRuntimeEntry {
  const PluginRuntimeEntry({
    required this.id,
    required this.name,
    required this.path,
    required this.enabled,
    required this.loaded,
    this.entryPoint,
    this.version,
    this.manifestExists = false,
    this.manifestValid = false,
    this.lastHealthCheck,
    this.diagnostics = const <String>[],
    this.error,
  });

  final String id;
  final String name;
  final String path;
  final bool enabled;
  final bool loaded;
  final String? entryPoint;
  final String? version;
  final bool manifestExists;
  final bool manifestValid;
  final PluginHealthCheck? lastHealthCheck;
  final List<String> diagnostics;
  final String? error;

  PluginRuntimeEntry copyWith({
    String? id,
    String? name,
    String? path,
    bool? enabled,
    bool? loaded,
    String? entryPoint,
    String? version,
    bool? manifestExists,
    bool? manifestValid,
    PluginHealthCheck? lastHealthCheck,
    List<String>? diagnostics,
    String? error,
    bool preserveError = true,
  }) {
    return PluginRuntimeEntry(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      enabled: enabled ?? this.enabled,
      loaded: loaded ?? this.loaded,
      entryPoint: entryPoint ?? this.entryPoint,
      version: version ?? this.version,
      manifestExists: manifestExists ?? this.manifestExists,
      manifestValid: manifestValid ?? this.manifestValid,
      lastHealthCheck: lastHealthCheck ?? this.lastHealthCheck,
      diagnostics: diagnostics ?? this.diagnostics,
      error: preserveError ? (error ?? this.error) : error,
    );
  }
}

class PluginRuntime extends ChangeNotifier {
  PluginRuntime({
    required PluginRegistry registry,
    required PluginRegistrar registrar,
    this.projectRootPath = '../../',
  })  : _registry = registry,
        _registrar = registrar;

  final PluginRegistry _registry;
  final PluginRegistrar _registrar;
  final String projectRootPath;

  final Map<String, PluginRuntimeEntry> _entries = {};
  final List<PluginRuntimeLogEvent> _events = [];
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  List<PluginRuntimeLogEvent> get events => List.unmodifiable(_events.reversed);

  List<PluginRuntimeLogEvent> logsForPlugin(String pluginId) {
    return events.where((event) => event.pluginId == pluginId).toList();
  }

  PluginRuntimeEntry? getEntry(String pluginId) => _entries[pluginId];

  List<PluginRuntimeEntry> get entries {
    final items = _entries.values.toList(growable: false);
    items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return items;
  }

  Future<void> load() async {
    _isLoading = true;
    _log(action: 'runtime.load.start', detail: 'Loading plugin registry');
    notifyListeners();

    try {
      final file = _registryManifestFile();
      if (!await file.exists()) {
        _log(
          action: 'runtime.load.empty',
          detail: 'Plugin registry file not found',
        );
        _entries.clear();
        return;
      }

      final content = await file.readAsString();
      final json = jsonDecode(content) as Map<String, dynamic>;
      final rawPlugins = json['plugins'] as List<dynamic>? ?? const [];

      _entries.clear();
      for (final item in rawPlugins) {
        final map = item as Map<String, dynamic>;
        final id = map['id'] as String?;
        final path = map['path'] as String?;
        if (id == null || path == null) {
          continue;
        }

        final enabled = map['enabled'] as bool? ?? true;
        final manifestFile = _pluginManifestFile(path);
        var name = id;
        String? error;
        var loaded = false;
        String? entryPoint;
        String? version;
        var manifestValid = false;
        final diagnostics = <String>[];
        final manifestExists = await manifestFile.exists();

        if (manifestExists) {
          try {
            final pluginJson = jsonDecode(await manifestFile.readAsString())
                as Map<String, dynamic>;
            final plugin = Plugin.fromJson(pluginJson);
            name = plugin.name;
            entryPoint = plugin.entryPoint;
            version = pluginJson['version'] as String?;
            manifestValid = true;
            diagnostics.add('Manifest loaded successfully');
            if (enabled) {
              _registrar(plugin.id);
              loaded = _registry.isRegistered(plugin.id);
              _registry.enable(plugin.id, enabled: true);
              diagnostics.add(loaded
                  ? 'Plugin registered and enabled'
                  : 'Plugin failed to register');
              _log(
                action: loaded ? 'plugin.load.success' : 'plugin.load.failed',
                pluginId: plugin.id,
                detail: loaded
                    ? 'Plugin loaded during runtime initialization'
                    : 'Registrar did not register plugin',
              );
            } else if (_registry.isRegistered(plugin.id)) {
              _registry.enable(plugin.id, enabled: false);
              diagnostics.add('Plugin is registered but disabled');
            }
          } catch (e) {
            error = 'Invalid plugin manifest: $e';
            diagnostics.add(error);
            _log(
              action: 'plugin.manifest.invalid',
              pluginId: id,
              detail: error,
            );
          }
        } else {
          error = 'Missing plugin.json';
          diagnostics.add(error);
          _log(
            action: 'plugin.manifest.missing',
            pluginId: id,
            detail: error,
          );
        }

        _entries[id] = PluginRuntimeEntry(
          id: id,
          name: name,
          path: path,
          enabled: enabled,
          loaded: loaded,
          entryPoint: entryPoint,
          version: version,
          manifestExists: manifestExists,
          manifestValid: manifestValid,
          diagnostics: diagnostics,
          error: error,
        );
      }
      await probeHealth(notify: false);
    } finally {
      _isLoading = false;
      _log(
          action: 'runtime.load.done', detail: 'Plugin registry load complete');
      notifyListeners();
    }
  }

  Future<void> probeHealth({String? pluginId, bool notify = true}) async {
    final targets = pluginId == null
        ? _entries.values.toList(growable: false)
        : _entries.values.where((entry) => entry.id == pluginId).toList();

    for (final entry in targets) {
      final diagnostics = <String>[...entry.diagnostics];
      final hasBuilder = _registry.getBuilder(entry.id) != null;
      final isRegistered = _registry.isRegistered(entry.id);

      final status = _determineHealth(
        entry: entry,
        hasBuilder: hasBuilder,
        isRegistered: isRegistered,
        diagnostics: diagnostics,
      );

      _entries[entry.id] = entry.copyWith(
        diagnostics: diagnostics,
        lastHealthCheck: PluginHealthCheck(
          status: status.status,
          message: status.message,
          checkedAt: DateTime.now(),
        ),
      );

      _log(
        action: 'plugin.health.probe',
        pluginId: entry.id,
        detail: '${status.status.name}: ${status.message}',
      );
    }

    if (notify) {
      notifyListeners();
    }
  }

  Future<void> setEnabled(String pluginId, bool enabled) async {
    final entry = _entries[pluginId];
    if (entry == null) {
      return;
    }

    var loaded = entry.loaded;
    String? error;

    if (enabled) {
      try {
        _registrar(pluginId);
        loaded = _registry.isRegistered(pluginId);
        _registry.enable(pluginId, enabled: true);
        _log(
          action: loaded ? 'plugin.enable.success' : 'plugin.enable.failed',
          pluginId: pluginId,
          detail: loaded
              ? 'Plugin enabled and registered'
              : 'Enable requested but plugin not registered',
        );
      } catch (e) {
        loaded = false;
        error = '$e';
        _log(
          action: 'plugin.enable.error',
          pluginId: pluginId,
          detail: error,
        );
      }
    } else {
      _registry.enable(pluginId, enabled: false);
      loaded = false;
      _log(
        action: 'plugin.disable',
        pluginId: pluginId,
        detail: 'Plugin disabled by runtime settings',
      );
    }

    _entries[pluginId] = entry.copyWith(
      enabled: enabled,
      loaded: loaded,
      error: error,
      preserveError: false,
    );
    await _writeRegistryManifest();
    await probeHealth(pluginId: pluginId, notify: false);
    notifyListeners();
  }

  void clearLogs() {
    _events.clear();
    _log(action: 'runtime.logs.cleared', detail: 'Runtime logs cleared');
    notifyListeners();
  }

  File _registryManifestFile() {
    return File('$projectRootPath/shared/plugin_manifests/plugins.json');
  }

  File _pluginManifestFile(String pluginPath) {
    return File('$projectRootPath$pluginPath/plugin.json');
  }

  Future<void> _writeRegistryManifest() async {
    final file = _registryManifestFile();
    final payload = {
      'plugins': _entries.values
          .map((entry) => {
                'id': entry.id,
                'enabled': entry.enabled,
                'path': entry.path,
              })
          .toList(growable: false),
    };
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
    _log(
      action: 'runtime.manifest.persisted',
      detail: 'Plugin registry persisted to disk',
    );
  }

  _HealthStatus _determineHealth({
    required PluginRuntimeEntry entry,
    required bool hasBuilder,
    required bool isRegistered,
    required List<String> diagnostics,
  }) {
    if (!entry.manifestExists) {
      diagnostics.add('Health: manifest file is missing');
      return const _HealthStatus(
        PluginHealthStatus.unhealthy,
        'Manifest missing',
      );
    }

    if (!entry.manifestValid) {
      diagnostics.add('Health: manifest is invalid');
      return const _HealthStatus(
        PluginHealthStatus.unhealthy,
        'Manifest invalid',
      );
    }

    if (!entry.enabled) {
      diagnostics.add('Health: plugin intentionally disabled');
      return const _HealthStatus(
        PluginHealthStatus.degraded,
        'Disabled by user',
      );
    }

    if (!isRegistered || !entry.loaded) {
      diagnostics.add('Health: plugin not registered in runtime');
      return const _HealthStatus(
        PluginHealthStatus.unhealthy,
        'Not registered',
      );
    }

    if (!hasBuilder) {
      diagnostics.add('Health: widget builder not available');
      return const _HealthStatus(
        PluginHealthStatus.degraded,
        'Builder missing',
      );
    }

    diagnostics.add('Health: plugin is operational');
    return const _HealthStatus(PluginHealthStatus.healthy, 'Operational');
  }

  void _log({
    required String action,
    required String detail,
    String? pluginId,
  }) {
    _events.add(
      PluginRuntimeLogEvent(
        timestamp: DateTime.now(),
        action: action,
        detail: detail,
        pluginId: pluginId,
      ),
    );

    if (_events.length > 300) {
      _events.removeRange(0, _events.length - 300);
    }
  }
}

class _HealthStatus {
  const _HealthStatus(this.status, this.message);

  final PluginHealthStatus status;
  final String message;
}
