import 'dart:convert';
import 'dart:io';
import 'package:maya_shared/plugin.dart';

class PluginLoader {
  static Future<List<Plugin>> loadFromManifests() async {
    final List<Plugin> plugins = [];

    try {
      // Read central registry
      final registryFile = File('shared/plugin_manifests/plugins.json');
      if (!await registryFile.exists()) {
        return plugins;
      }

      final registryContent = await registryFile.readAsString();
      final registryJson = jsonDecode(registryContent) as Map<String, dynamic>;
      final List<dynamic> pluginEntries =
          registryJson['plugins'] as List<dynamic>? ?? [];

      for (final entry in pluginEntries) {
        final path = entry['path'] as String;
        final enabled = entry['enabled'] as bool? ?? true;
        if (!enabled) continue;

        try {
          // Path is relative to project root; plugin.json lives alongside the path
          final pluginFile = File('$path/plugin.json');
          if (await pluginFile.exists()) {
            final content = await pluginFile.readAsString();
            final json = jsonDecode(content) as Map<String, dynamic>;
            final plugin = Plugin.fromJson(json);
            plugins.add(Plugin(
              id: plugin.id,
              name: plugin.name,
              entryPoint: plugin.entryPoint,
              icon: plugin.icon,
              category: plugin.category,
              enabled: enabled,
            ));
          }
        } catch (e) {
          // Skip plugin if manifest unreadable
          continue;
        }
      }
    } catch (e) {
      // Return empty list on failure
    }

    return plugins;
  }
}
