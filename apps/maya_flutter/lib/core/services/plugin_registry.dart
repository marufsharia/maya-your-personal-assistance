import 'package:flutter/material.dart';
import 'package:maya_shared/plugin.dart';

typedef WidgetBuilder = Widget Function();

class PluginRegistry {
  static final PluginRegistry _instance = PluginRegistry._internal();
  factory PluginRegistry() => _instance;
  PluginRegistry._internal();

  final Map<String, Plugin> _plugins = {};
  final Map<String, WidgetBuilder> _builders = {};
  final Map<String, IconData> _iconMapping = {};

  void register(Plugin plugin, WidgetBuilder builder, {IconData? icon}) {
    _plugins[plugin.id] = plugin;
    _builders[plugin.id] = builder;
    if (icon != null) {
      _iconMapping[plugin.id] = icon;
    }
  }

  void enable(String pluginId, {bool enabled = true}) {
    final plugin = _plugins[pluginId];
    if (plugin != null) {
      _plugins[pluginId] = Plugin(
        id: plugin.id,
        name: plugin.name,
        entryPoint: plugin.entryPoint,
        icon: plugin.icon,
        category: plugin.category,
        enabled: enabled,
      );
    }
  }

  List<Plugin> getEnabledPlugins() {
    return _plugins.values.where((p) => p.enabled).toList();
  }

  List<Plugin> getAllPlugins() {
    return _plugins.values.toList();
  }

  WidgetBuilder? getBuilder(String pluginId) {
    return _builders[pluginId];
  }

  IconData? getIcon(String pluginId) {
    return _iconMapping[pluginId];
  }

  bool isRegistered(String pluginId) {
    return _plugins.containsKey(pluginId);
  }
}
