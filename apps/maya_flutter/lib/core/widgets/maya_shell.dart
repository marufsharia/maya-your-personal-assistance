import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:maya_flutter/core/plugin_registry.dart';
import 'package:maya_flutter/core/services/plugin_runtime.dart';
import 'package:maya_flutter/src/rust_bridge.dart' as rust_bridge;
import 'package:maya_shared/plugin.dart';

import '../../features/ai/presentation/ai_page.dart';
import '../../features/ai/domain/ai_compose_request.dart';
import '../../modules/clipboard/views/clipboard_page.dart';
import '../../features/command_bar/data/default_command_registry.dart';
import '../../features/command_bar/domain/command_item.dart';
import '../../features/command_bar/presentation/command_bar_page.dart';
import '../../features/command_bar/presentation/widgets/command_palette.dart';
import '../../features/notes/presentation/notes_page.dart';
import '../../features/os_control/presentation/os_control_page.dart';
import '../../features/smart_keyboard/presentation/pages/smart_keyboard_page.dart';
import '../../features/smart_keyboard/presentation/screens/settings_screen.dart';
import '../../core/services/os_control_service.dart';
import '../../features/ai/presentation/ai_response_dialog.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/translator/presentation/translator_page.dart';
import '../../features/voice/presentation/voice_page.dart';
import '../../widgets/search_bar.dart';
import 'maya_sidebar.dart';

class MayaShell extends StatefulWidget {
  const MayaShell({super.key});

  @override
  State<MayaShell> createState() => _MayaShellState();
}

class _MayaShellState extends State<MayaShell> {
  int _selectedIndex = 0;
  bool _sidebarCollapsed = false;
  final PluginRegistry _registry = PluginRegistry();
  late final PluginRuntime _pluginRuntime;
  final _commandRegistry = const DefaultCommandRegistry();
  final _aiInputController = TextEditingController();
  final ValueNotifier<AiComposeRequest?> _aiComposeRequest =
      ValueNotifier<AiComposeRequest?>(null);

  late final List<_NavItem> _items = [];
  bool _pluginsLoaded = false;

  @override
  void initState() {
    super.initState();
    _pluginRuntime = PluginRuntime(
      registry: _registry,
      registrar: _registerPluginById,
    );
    _pluginRuntime.addListener(_onPluginRuntimeChanged);
    _loadPlugins();
  }

  Future<void> _loadPlugins() async {
    try {
      await _pluginRuntime.load();
      if (_pluginRuntime.entries.isEmpty && _registry.getAllPlugins().isEmpty) {
        // Fallback when manifest files are unavailable in this runtime context.
        _registerDefaultPlugins();
      }
    } catch (_) {
      _registerDefaultPlugins();
    }
    _rebuildNavItems();
  }

  void _onPluginRuntimeChanged() {
    if (!mounted) {
      return;
    }
    _rebuildNavItems();
  }

  void _rebuildNavItems() {
    final enabledPlugins = _registry.getEnabledPlugins();
    final navItems = enabledPlugins.map((plugin) {
      final builder = _registry.getBuilder(plugin.id);
      final iconData = _registry.getIcon(plugin.id);
      return _NavItem(
        label: plugin.name,
        icon: iconData ?? Icons.extension_rounded,
        page: builder != null ? builder() : _PlaceholderPage(id: plugin.id),
        pluginId: plugin.id,
      );
    }).toList();

    // Ensure smart_keyboard is in the list
    if (!navItems.any((item) => item.pluginId == 'smart_keyboard')) {
      navItems.add(
        _NavItem(
          label: 'Smart Keyboard',
          icon: Icons.keyboard_alt_rounded,
          page: const SmartKeyboardPage(),
          pluginId: 'smart_keyboard',
        ),
      );
    }

    navItems.add(
      _NavItem(
        label: 'Settings',
        icon: Icons.settings_rounded,
        page: SettingsPage(pluginRuntime: _pluginRuntime),
        pluginId: 'settings',
      ),
    );

    navItems.add(
      const _NavItem(
        label: 'Keyboard Settings',
        icon: Icons.tune_rounded,
        page: SmartKeyboardSettingsScreen(),
        pluginId: 'smart_keyboard_settings',
      ),
    );

    final nextIndex = _selectedIndex >= navItems.length
        ? (navItems.length - 1).clamp(0, navItems.length)
        : _selectedIndex;

    setState(() {
      _items
        ..clear()
        ..addAll(navItems);
      _selectedIndex = navItems.isEmpty ? 0 : nextIndex;
      _pluginsLoaded = true;
    });
  }

  void _registerPluginById(String id) {
    switch (id) {
      case 'command_bar':
        _registry.register(
          const Plugin(
            id: 'command_bar',
            name: 'Command',
            entryPoint:
                'lib/features/command_bar/presentation/command_bar_page.dart',
          ),
          () => CommandBarPage(onOpenCommandBar: _openCommandBar),
          icon: Icons.keyboard_command_key_rounded,
        );
        break;
      case 'voice':
        _registry.register(
          const Plugin(
            id: 'voice',
            name: 'Voice',
            entryPoint: 'lib/features/voice/presentation/voice_page.dart',
          ),
          () => VoicePage(onSendToAi: _sendVoiceToAi),
          icon: Icons.keyboard_voice_rounded,
        );
        break;
      case 'clipboard':
        _registry.register(
          const Plugin(
            id: 'clipboard',
            name: 'Clipboard',
            entryPoint: 'lib/modules/clipboard/views/clipboard_page.dart',
          ),
          () => const ClipboardPage(),
          icon: Icons.content_paste_rounded,
        );
        break;
      case 'translator':
        _registry.register(
          const Plugin(
            id: 'translator',
            name: 'Translator',
            entryPoint:
                'lib/features/translator/presentation/translator_page.dart',
          ),
          () => const TranslatorPage(),
          icon: Icons.translate_rounded,
        );
        break;
      case 'notes':
        _registry.register(
          const Plugin(
            id: 'notes',
            name: 'Notes',
            entryPoint: 'lib/features/notes/presentation/notes_page.dart',
          ),
          () => const NotesPage(),
          icon: Icons.sticky_note_2_rounded,
        );
        break;
      case 'ai_tools':
        _registry.register(
          const Plugin(
            id: 'ai_tools',
            name: 'AI',
            entryPoint: 'lib/features/ai/presentation/ai_page.dart',
          ),
          () => AiPage(
            inputController: _aiInputController,
            composeRequestListenable: _aiComposeRequest,
          ),
          icon: Icons.auto_awesome_rounded,
        );
        break;
      case 'smart_keyboard':
        _registry.register(
          const Plugin(
            id: 'smart_keyboard',
            name: 'Smart Keyboard',
            entryPoint:
                'lib/features/smart_keyboard/presentation/pages/smart_keyboard_page.dart',
          ),
          () => const SmartKeyboardPage(),
          icon: Icons.keyboard_alt_rounded,
        );
        break;
      case 'os_control':
        _registry.register(
          const Plugin(
            id: 'os_control',
            name: 'OS Control',
            entryPoint:
                'lib/features/os_control/presentation/os_control_page.dart',
          ),
          () => const OsControlPage(),
          icon: Icons.settings_applications_rounded,
        );
        break;
    }
  }

  void _registerDefaultPlugins() {
    _registerPluginById('command_bar');
    _registerPluginById('voice');
    _registerPluginById('clipboard');
    _registerPluginById('translator');
    _registerPluginById('notes');
    _registerPluginById('ai_tools');
    _registerPluginById('os_control');
    _registerPluginById('smart_keyboard');
    // Settings is added separately as a core feature
  }

  @override
  void dispose() {
    _pluginRuntime.removeListener(_onPluginRuntimeChanged);
    _pluginRuntime.dispose();
    _aiComposeRequest.dispose();
    _aiInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktopLayout = MediaQuery.sizeOf(context).width >= 960;
    final colorScheme = Theme.of(context).colorScheme;

    // Show loading indicator until plugins are loaded
    if (!_pluginsLoaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.digit1, control: true):
            _SwitchTabIntent(0),
        SingleActivator(LogicalKeyboardKey.digit2, control: true):
            _SwitchTabIntent(1),
        SingleActivator(LogicalKeyboardKey.digit3, control: true):
            _SwitchTabIntent(2),
        SingleActivator(LogicalKeyboardKey.digit4, control: true):
            _SwitchTabIntent(3),
        SingleActivator(LogicalKeyboardKey.digit5, control: true):
            _SwitchTabIntent(4),
        SingleActivator(LogicalKeyboardKey.digit6, control: true):
            _SwitchTabIntent(5),
        SingleActivator(LogicalKeyboardKey.digit7, control: true):
            _SwitchTabIntent(6),
        SingleActivator(LogicalKeyboardKey.space, control: true):
            _OpenCommandBarIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _SwitchTabIntent: CallbackAction<_SwitchTabIntent>(
            onInvoke: (intent) {
              if (intent.index >= 0 && intent.index < _items.length) {
                setState(() => _selectedIndex = intent.index);
              }
              return null;
            },
          ),
          _OpenCommandBarIntent: CallbackAction<_OpenCommandBarIntent>(
            onInvoke: (_) {
              _openCommandBar();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  colorScheme.surface,
                  colorScheme.surfaceContainerLowest,
                  colorScheme.surfaceContainerLow.withValues(alpha: 0.92),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    const SizedBox(height: 12),
                    Expanded(
                      child: isDesktopLayout
                          ? _buildDesktopBody(context)
                          : _buildMobileBody(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.84),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colorScheme.outlineVariant),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    colorScheme.primary,
                    colorScheme.primaryContainer,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: colorScheme.onPrimary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Maya',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Your personal workspace',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            const SizedBox(width: 18),
            if (MediaQuery.sizeOf(context).width >= 1040)
              Row(
                children: <Widget>[
                  _buildTopMenuItem(
                    context,
                    title: 'File',
                    items: <PopupMenuEntry<String>>[
                      const PopupMenuItem(
                          value: 'new-note', child: Text('New note')),
                      const PopupMenuItem(
                          value: 'open-commands',
                          child: Text('Command palette')),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                          value: 'settings', child: Text('Settings')),
                    ],
                  ),
                  _buildTopMenuItem(
                    context,
                    title: 'Edit',
                    items: <PopupMenuEntry<String>>[
                      const PopupMenuItem(
                          value: 'toggle-tab-1', child: Text('Focus notes')),
                      const PopupMenuItem(
                          value: 'toggle-tab-2', child: Text('Focus AI')),
                    ],
                  ),
                  _buildTopMenuItem(
                    context,
                    title: 'View',
                    items: <PopupMenuEntry<String>>[
                      PopupMenuItem(
                        value: 'toggle-sidebar',
                        child: Text(_sidebarCollapsed
                            ? 'Expand sidebar'
                            : 'Collapse sidebar'),
                      ),
                    ],
                  ),
                  _buildTopMenuItem(
                    context,
                    title: 'Window',
                    items: <PopupMenuEntry<String>>[
                      const PopupMenuItem(
                          value: 'settings', child: Text('Open settings')),
                    ],
                  ),
                  _buildTopMenuItem(
                    context,
                    title: 'Help',
                    items: <PopupMenuEntry<String>>[
                      const PopupMenuItem(
                          value: 'about', child: Text('About Maya')),
                    ],
                  ),
                ],
              ),
            const SizedBox(width: 16),
            Expanded(
              child: AppSearchBar(
                readOnly: true,
                hintText: 'Search notes, files, or AI commands...',
                onTap: _openCommandBar,
              ),
            ),
            const SizedBox(width: 16),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.16),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: colorScheme.primary,
                    child: Text(
                      'M',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: colorScheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Maya Workspace',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                      ),
                      Text(
                        'Local account',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  PopupMenuButton<String>(
                    tooltip: 'Account',
                    onSelected: (value) {
                      switch (value) {
                        case 'settings':
                          final settingsIndex = _items.indexWhere(
                            (item) => item.pluginId == 'settings',
                          );
                          if (settingsIndex != -1) {
                            setState(() => _selectedIndex = settingsIndex);
                          }
                          return;
                        case 'commands':
                          _openCommandBar();
                          return;
                        case 'toggle-sidebar':
                          setState(
                              () => _sidebarCollapsed = !_sidebarCollapsed);
                          return;
                        case 'about':
                          _showAboutDialog();
                          return;
                      }
                    },
                    itemBuilder: (context) => const <PopupMenuEntry<String>>[
                      PopupMenuItem(
                          value: 'settings', child: Text('Open settings')),
                      PopupMenuItem(
                          value: 'commands', child: Text('Command palette')),
                      PopupMenuDivider(),
                      PopupMenuItem(value: 'about', child: Text('About Maya')),
                    ],
                    child: const Icon(Icons.expand_more_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              tooltip: 'Open Rust Keyboard Window',
              onPressed: _openNativeKeyboardWindow,
              icon: const Icon(Icons.keyboard_alt_rounded),
            ),
            const SizedBox(width: 8),
            if (Platform.isWindows)
              IconButton(
                tooltip: 'Rust Window',
                onPressed: _openRustDialog,
                icon: const Icon(Icons.desktop_windows, size: 20),
              ),
            if (Platform.isWindows) const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.16),
                ),
              ),
              child: Text(
                'Ctrl + Space',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip:
                  _sidebarCollapsed ? 'Expand sidebar' : 'Collapse sidebar',
              onPressed: () =>
                  setState(() => _sidebarCollapsed = !_sidebarCollapsed),
              icon: Icon(
                _sidebarCollapsed
                    ? Icons.view_sidebar_rounded
                    : Icons.view_sidebar_outlined,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopMenuItem(
    BuildContext context, {
    required String title,
    required List<PopupMenuEntry<String>> items,
  }) {
    return PopupMenuButton<String>(
      tooltip: title,
      onSelected: (value) {
        switch (value) {
          case 'new-note':
            final notesIndex =
                _items.indexWhere((item) => item.pluginId == 'notes');
            if (notesIndex != -1) {
              setState(() => _selectedIndex = notesIndex);
            }
            return;
          case 'open-commands':
            _openCommandBar();
            return;
          case 'settings':
            final settingsIndex =
                _items.indexWhere((item) => item.pluginId == 'settings');
            if (settingsIndex != -1) {
              setState(() => _selectedIndex = settingsIndex);
            }
            return;
          case 'toggle-sidebar':
            setState(() => _sidebarCollapsed = !_sidebarCollapsed);
            return;
          case 'toggle-tab-1':
            final notesIndex =
                _items.indexWhere((item) => item.pluginId == 'notes');
            if (notesIndex != -1) {
              setState(() => _selectedIndex = notesIndex);
            }
            return;
          case 'toggle-tab-2':
            final aiIndex =
                _items.indexWhere((item) => item.pluginId == 'ai_tools');
            if (aiIndex != -1) {
              setState(() => _selectedIndex = aiIndex);
            }
            return;
          case 'about':
            _showAboutDialog();
            return;
        }
      },
      itemBuilder: (_) => items,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          title,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }

  Future<void> _openRustDialog() async {
    final msgController = TextEditingController();
    var windowCreated = false;

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Rust Native Window'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Send messages to a native Rust window. '
                    'The DLL must be available in the app directory.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  if (windowCreated)
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        border: Border.all(color: Colors.green),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '✓ Window created',
                        style: TextStyle(color: Colors.green, fontSize: 12),
                      ),
                    ),
                  if (windowCreated) const SizedBox(height: 12),
                  TextField(
                    controller: msgController,
                    decoration: InputDecoration(
                      hintText: 'Message to send',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Status: ${rust_bridge.getRustBridgeStatus()['initialized'] == true ? 'DLL loaded ✓' : 'DLL not loaded'}',
                    style: TextStyle(
                      fontSize: 10,
                      color: rust_bridge.getRustBridgeStatus()['initialized'] ==
                              true
                          ? Colors.green
                          : Colors.orange,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton.icon(
                  onPressed: () {
                    try {
                      rust_bridge.createRustWindow();
                      setState(() => windowCreated = true);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('✓ Rust window created'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        print('Error creating Rust window: $e');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Create Window'),
                ),
                TextButton.icon(
                  onPressed: () {
                    final text = msgController.text.trim();
                    if (text.isEmpty) return;
                    try {
                      final code = rust_bridge.sendToRust(text);
                      if (mounted) {
                        final msg = code == 0
                            ? '✓ Message sent (code: $code)'
                            : '✗ Send failed (code: $code)';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(msg),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.send),
                  label: const Text('Send'),
                ),
                TextButton(
                  onPressed: () {
                    msgController.dispose();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('About Maya'),
          content: const Text(
            'Maya is a local productivity workspace with notes, AI, voice, clipboard, translation, and plugin runtime controls.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _sendVoiceToAi(AiComposeRequest request) {
    _aiInputController.text = request.text;
    _aiComposeRequest.value = request;
    final aiIndex = _items.indexWhere((item) => item.pluginId == 'ai_tools');
    if (aiIndex != -1) {
      setState(() => _selectedIndex = aiIndex);
    }
  }

  void _openNativeKeyboardWindow() {
    try {
      final code = rust_bridge.RustBridge.createRustWindow();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              code == 0
                  ? 'Rust keyboard window opened'
                  : 'Rust keyboard window returned code $code',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open Rust keyboard window: $e')),
        );
      }
    }
  }

  Future<void> _openCommandBar() async {
    final selected = await showDialog<CommandItem>(
      context: context,
      builder: (context) {
        return CommandPalette(
          staticCommands: _buildStaticCommands(),
          registry: _commandRegistry,
        );
      },
    );

    if (!mounted || selected == null) {
      return;
    }

    await _executeCommand(selected);
  }

  List<CommandItem> _buildStaticCommands() {
    final commands = <CommandItem>[];

    for (var i = 0; i < _items.length; i++) {
      final item = _items[i];
      commands.add(
        CommandItem(
          id: 'navigate:$i',
          title: 'Open ${item.label}',
          subtitle: 'Navigation',
          icon: item.icon,
          category: CommandCategory.navigation,
          actionType: CommandActionType.navigate,
          payload: '$i',
          keywords: ['tab', 'navigate', item.label.toLowerCase()],
        ),
      );
    }

    commands.addAll([
      const CommandItem(
        id: 'search-web-maya',
        title: 'Search the web for Maya productivity tips',
        subtitle: 'Quick action',
        icon: Icons.language_rounded,
        category: CommandCategory.web,
        actionType: CommandActionType.searchWeb,
        payload: 'Maya productivity assistant',
        keywords: ['web', 'search', 'google'],
      ),
      const CommandItem(
        id: 'search-apps-files',
        title: 'Search apps and files',
        subtitle: 'Quick action',
        icon: Icons.travel_explore_rounded,
        category: CommandCategory.files,
        actionType: CommandActionType.systemSearch,
        payload: 'search:',
        keywords: ['apps', 'files', 'launcher', 'system'],
      ),
    ]);

    return commands;
  }

  Future<void> _executeCommand(CommandItem command) async {
    switch (command.actionType) {
      case CommandActionType.navigate:
        final index = int.tryParse(command.payload);
        if (index != null && index >= 0 && index < _items.length) {
          setState(() => _selectedIndex = index);
        }
        return;
      case CommandActionType.searchWeb:
        final query = Uri.encodeComponent(command.payload.trim());
        if (query.isEmpty) return;
        final uri = Uri.parse('https://www.google.com/search?q=$query');
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to open web browser.')),
          );
        }
        return;
      case CommandActionType.openAction:
        return;
      case CommandActionType.systemSearch:
        await _openCommandBar();
        return;
      case CommandActionType.osControl:
        await _executeOsCommand(command.payload);
        return;
      case CommandActionType.aiQuery:
        await _executeAiCommand(command.payload);
        return;
    }
  }

  Future<void> _executeAiCommand(String payload) async {
    if (payload == 'open-page') {
      final idx = _items.indexWhere((i) => i.pluginId == 'ai_tools');
      if (idx != -1 && mounted) setState(() => _selectedIndex = idx);
      return;
    }

    if (!mounted) return;

    // Get clipboard text for clipboard-based commands
    String clipboardText = '';
    if (payload.contains('clipboard')) {
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        clipboardText = data?.text ?? '';
      } catch (_) {}
    }

    final title = aiPayloadTitle(payload);
    final stream = buildAiStream(payload, clipboardText: clipboardText);

    if (!mounted) return;
    await AiResponseDialog.show(context, title: title, stream: stream);
  }

  Future<void> _executeOsCommand(String payload) async {
    final parts = payload.split(':');
    final action = parts.first;
    final arg = parts.length > 1 ? parts.sublist(1).join(':') : '';

    switch (action) {
      case 'open-page':
        final idx = _items.indexWhere((i) => i.pluginId == 'os_control');
        if (idx != -1 && mounted) setState(() => _selectedIndex = idx);
        return;
      case 'run':
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (_) => _ShellResultDialog(command: arg),
        );
        return;
      case 'launch':
        final ok = await OsControlService.instance.launchApp(arg);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ok ? 'Launched "$arg"' : 'Could not launch "$arg"'),
            behavior: SnackBarBehavior.floating,
          ));
        }
        return;
      case 'kill':
        final ok = OsControlService.instance.killProcess(arg);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(ok ? 'Killed "$arg"' : 'Could not kill "$arg"'),
            behavior: SnackBarBehavior.floating,
          ));
        }
        return;
      case 'focus':
        OsControlService.instance.focusWindow(arg);
        return;
      case 'minimize':
        OsControlService.instance.minimizeWindow(arg);
        return;
      case 'maximize':
        OsControlService.instance.maximizeWindow(arg);
        return;
      case 'close':
        OsControlService.instance.closeWindow(arg);
        return;
      case 'volume':
        final level = int.tryParse(arg);
        if (level != null) OsControlService.instance.setVolume(level);
        return;
      case 'get-volume':
        final vol = OsControlService.instance.getVolume();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(vol != null ? 'Volume: $vol%' : 'Volume unavailable'),
            behavior: SnackBarBehavior.floating,
          ));
        }
        return;
      case 'list-windows':
      case 'list-processes':
      case 'system-info':
        final idx = _items.indexWhere((i) => i.pluginId == 'os_control');
        if (idx != -1 && mounted) setState(() => _selectedIndex = idx);
        return;
    }
  }

  Widget _buildDesktopBody(BuildContext context) {
    final isExpanded = !_sidebarCollapsed;
    return Row(
      children: [
        MayaSidebar(
          items: _items
              .asMap()
              .entries
              .map((entry) => MayaSidebarItem(
                    label: entry.value.label,
                    icon: entry.value.icon,
                    id: entry.value.pluginId,
                    keyboardShortcut: 'Ctrl+${entry.key + 1}',
                  ))
              .toList(),
          selectedIndex: _selectedIndex,
          onItemSelected: (index) => setState(() => _selectedIndex = index),
          isExpanded: isExpanded,
          onToggle: () =>
              setState(() => _sidebarCollapsed = !_sidebarCollapsed),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 20, 20),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey<int>(_selectedIndex),
                child: _items[_selectedIndex].page,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileBody() {
    final colorScheme = Theme.of(context).colorScheme;
    final showBottomNavigation = _items.length >= 2;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey<int>(_selectedIndex),
                child: _items[_selectedIndex].page,
              ),
            ),
          ),
        ),
        if (showBottomNavigation)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: NavigationBar(
              selectedIndex: _selectedIndex,
              backgroundColor: Colors.transparent,
              indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              destinations: _items
                  .map(
                    (item) => NavigationDestination(
                      icon: Icon(item.icon),
                      label: item.label,
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
      ],
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.page,
    required this.pluginId,
  });

  final String label;
  final IconData icon;
  final Widget page;
  final String pluginId;
}

class _SwitchTabIntent extends Intent {
  const _SwitchTabIntent(this.index);

  final int index;
}

class _OpenCommandBarIntent extends Intent {
  const _OpenCommandBarIntent();
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Plugin "$id" page not found.'),
    );
  }
}

// ── Shell result dialog (for "run:" commands from command palette) ─────────────

class _ShellResultDialog extends StatefulWidget {
  const _ShellResultDialog({required this.command});
  final String command;

  @override
  State<_ShellResultDialog> createState() => _ShellResultDialogState();
}

class _ShellResultDialogState extends State<_ShellResultDialog> {
  CommandResult? _result;

  @override
  void initState() {
    super.initState();
    final r = OsControlService.instance.runCommand(widget.command);
    setState(() => _result = r);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final result = _result;
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.terminal_rounded, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.command,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: result == null
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (result.stdout.isNotEmpty)
                      SelectableText(result.stdout,
                          style: const TextStyle(
                              fontFamily: 'monospace', fontSize: 12)),
                    if (result.stderr.isNotEmpty)
                      SelectableText(result.stderr,
                          style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: cs.error)),
                    if (result.stdout.isEmpty && result.stderr.isEmpty)
                      Text('(no output)',
                          style: TextStyle(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
      ),
      actions: [
        if (result != null)
          Text('exit ${result.exitCode}',
              style: TextStyle(
                  fontSize: 11,
                  color:
                      result.succeeded ? const Color(0xFF059669) : cs.error)),
        const Spacer(),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
