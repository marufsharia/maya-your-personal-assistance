import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:maya_flutter/core/plugin_registry.dart';
import 'package:maya_flutter/core/services/plugin_runtime.dart';
import 'package:maya_shared/plugin.dart';

import '../../features/ai/presentation/ai_page.dart';
import '../../features/ai/domain/ai_compose_request.dart';
import '../../features/clipboard/presentation/clipboard_page.dart';
import '../../features/command_bar/data/default_command_registry.dart';
import '../../features/command_bar/domain/command_item.dart';
import '../../features/command_bar/presentation/command_bar_page.dart';
import '../../features/command_bar/presentation/widgets/command_palette.dart';
import '../../features/notes/presentation/notes_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/translator/presentation/translator_page.dart';
import '../../features/voice/presentation/voice_page.dart';

class MayaShell extends StatefulWidget {
  const MayaShell({super.key});

  @override
  State<MayaShell> createState() => _MayaShellState();
}

class _MayaShellState extends State<MayaShell> {
  int _selectedIndex = 0;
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

    navItems.add(
      _NavItem(
        label: 'Settings',
        icon: Icons.settings_rounded,
        page: SettingsPage(pluginRuntime: _pluginRuntime),
        pluginId: 'settings',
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
            entryPoint:
                'lib/features/clipboard/presentation/clipboard_page.dart',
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
    }
  }

  void _registerDefaultPlugins() {
    _registerPluginById('command_bar');
    _registerPluginById('voice');
    _registerPluginById('clipboard');
    _registerPluginById('translator');
    _registerPluginById('notes');
    _registerPluginById('ai_tools');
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
          child: Scaffold(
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
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Maya',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 2),
              Text(
                'Your Personal Assistance',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const Spacer(),
          Text(
            'Ctrl + Space',
            style: Theme.of(context).textTheme.labelLarge,
          ),
        ],
      ),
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
        actionType: CommandActionType.openAction,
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
        if (query.isEmpty) {
          return;
        }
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
        if (!mounted) {
          return;
        }
        final message = command.payload.startsWith('search:')
            ? 'System app/file search integration is queued for Phase 2.'
            : 'Action is ready but not wired yet.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        return;
    }
  }

  Widget _buildDesktopBody(BuildContext context) {
    return Row(
      children: [
        NavigationRail(
          selectedIndex: _selectedIndex,
          extended: MediaQuery.sizeOf(context).width >= 1200,
          minExtendedWidth: 220,
          onDestinationSelected: (index) =>
              setState(() => _selectedIndex = index),
          destinations: _items
              .map(
                (item) => NavigationRailDestination(
                  icon: Icon(item.icon),
                  label: Text(item.label),
                ),
              )
              .toList(growable: false),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(20),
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
    final showBottomNavigation = _items.length >= 2;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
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
          NavigationBar(
            selectedIndex: _selectedIndex,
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
