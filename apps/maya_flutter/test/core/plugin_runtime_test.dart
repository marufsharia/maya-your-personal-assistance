import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maya_flutter/core/plugin_registry.dart';
import 'package:maya_flutter/core/services/plugin_runtime.dart';
import 'package:maya_shared/plugin.dart';

void main() {
  test('loads enabled plugins from manifest', () async {
    final rootDir = await _createTempPluginProject();
    final registry = PluginRegistry();
    final runtime = PluginRuntime(
      registry: registry,
      registrar: (pluginId) {
        if (pluginId == 'test_plugin_runtime') {
          registry.register(
            const Plugin(
              id: 'test_plugin_runtime',
              name: 'Test Runtime Plugin',
              entryPoint: 'lib/test.dart',
            ),
            () => const SizedBox.shrink(),
            icon: Icons.extension_rounded,
          );
        }
      },
      projectRootPath: '${rootDir.path}/',
    );

    await runtime.load();

    final entry =
        runtime.entries.singleWhere((e) => e.id == 'test_plugin_runtime');
    expect(entry.enabled, isTrue);
    expect(entry.loaded, isTrue);
    expect(
        registry.getEnabledPlugins().any((p) => p.id == 'test_plugin_runtime'),
        isTrue);
  });

  test('setEnabled persists manifest and disables plugin', () async {
    final rootDir = await _createTempPluginProject();
    final registry = PluginRegistry();
    final runtime = PluginRuntime(
      registry: registry,
      registrar: (pluginId) {
        if (pluginId == 'test_plugin_runtime') {
          registry.register(
            const Plugin(
              id: 'test_plugin_runtime',
              name: 'Test Runtime Plugin',
              entryPoint: 'lib/test.dart',
            ),
            () => const SizedBox.shrink(),
            icon: Icons.extension_rounded,
          );
        }
      },
      projectRootPath: '${rootDir.path}/',
    );

    await runtime.load();
    await runtime.setEnabled('test_plugin_runtime', false);

    final manifest = File(
      '${rootDir.path}/shared/plugin_manifests/plugins.json',
    );
    final decoded =
        jsonDecode(await manifest.readAsString()) as Map<String, dynamic>;
    final plugins = decoded['plugins'] as List<dynamic>;
    final plugin = plugins.cast<Map<String, dynamic>>().singleWhere(
          (item) => item['id'] == 'test_plugin_runtime',
        );

    expect(plugin['enabled'], isFalse);
    expect(
        registry.getEnabledPlugins().any((p) => p.id == 'test_plugin_runtime'),
        isFalse);
  });

  test('probeHealth records health and event logs', () async {
    final rootDir = await _createTempPluginProject();
    final registry = PluginRegistry();
    final runtime = PluginRuntime(
      registry: registry,
      registrar: (pluginId) {
        if (pluginId == 'test_plugin_runtime') {
          registry.register(
            const Plugin(
              id: 'test_plugin_runtime',
              name: 'Test Runtime Plugin',
              entryPoint: 'lib/test.dart',
            ),
            () => const SizedBox.shrink(),
            icon: Icons.extension_rounded,
          );
        }
      },
      projectRootPath: '${rootDir.path}/',
    );

    await runtime.load();
    await runtime.probeHealth(pluginId: 'test_plugin_runtime');

    final entry = runtime.getEntry('test_plugin_runtime');
    expect(entry, isNotNull);
    expect(entry!.lastHealthCheck, isNotNull);
    expect(entry.lastHealthCheck!.status, PluginHealthStatus.healthy);
    expect(runtime.logsForPlugin('test_plugin_runtime').isNotEmpty, isTrue);
  });
}

Future<Directory> _createTempPluginProject() async {
  final root =
      await Directory.systemTemp.createTemp('maya_plugin_runtime_test_');
  await Directory('${root.path}/shared/plugin_manifests')
      .create(recursive: true);
  await Directory('${root.path}/plugins/test_plugin_runtime').create(
    recursive: true,
  );

  final registryManifest =
      File('${root.path}/shared/plugin_manifests/plugins.json');
  await registryManifest.writeAsString(
    jsonEncode({
      'plugins': [
        {
          'id': 'test_plugin_runtime',
          'enabled': true,
          'path': 'plugins/test_plugin_runtime',
        }
      ]
    }),
  );

  final pluginManifest =
      File('${root.path}/plugins/test_plugin_runtime/plugin.json');
  await pluginManifest.writeAsString(
    jsonEncode({
      'id': 'test_plugin_runtime',
      'name': 'Test Runtime Plugin',
      'version': '0.1.0',
      'entry': 'lib/test.dart',
    }),
  );

  return root;
}
