/// R7: OS Command Registry
///
/// Generates dynamic CommandItems for OS operations based on the current
/// query string. Integrated into the command palette alongside system search.
library;

import 'package:flutter/material.dart';

import '../../command_bar/domain/command_item.dart';

class OsCommandRegistry {
  const OsCommandRegistry();

  /// Returns OS-related commands that match [query].
  List<CommandItem> build(String query) {
    final q = query.trim().toLowerCase();
    final commands = <CommandItem>[];

    // Static OS commands (always shown when query matches)
    for (final cmd in _staticCommands()) {
      if (cmd.matches(query)) commands.add(cmd);
    }

    if (q.isEmpty) return commands;

    // "run <cmd>" / "> <cmd>" / "$ <cmd>" → shell execution
    if (q.startsWith('run ') || q.startsWith('> ') || q.startsWith(r'$ ')) {
      final rawCmd = query.trim().replaceFirst(RegExp(r'^(run |> |\$ )'), '');
      if (rawCmd.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:run:$rawCmd',
          title: 'Run: $rawCmd',
          subtitle: 'Execute shell command',
          icon: Icons.terminal_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'run:$rawCmd',
          keywords: const ['shell', 'terminal', 'cmd', 'execute'],
          dynamic: true,
        ));
      }
    }

    // "kill <name>" → kill process
    if (q.startsWith('kill ')) {
      final target = query.trim().substring(5).trim();
      if (target.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:kill:$target',
          title: 'Kill process: $target',
          subtitle: 'Terminate by name or PID',
          icon: Icons.cancel_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'kill:$target',
          keywords: const ['kill', 'terminate', 'process', 'stop'],
          dynamic: true,
        ));
      }
    }

    // "open <app>" / "launch <app>"
    if (q.startsWith('open ') || q.startsWith('launch ')) {
      final app = query.trim().replaceFirst(RegExp(r'^(open |launch )'), '');
      if (app.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:launch:$app',
          title: 'Launch: $app',
          subtitle: 'Open application',
          icon: Icons.rocket_launch_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'launch:$app',
          keywords: const ['open', 'launch', 'start', 'app'],
          dynamic: true,
        ));
      }
    }

    // "focus <window>" / "switch to <window>"
    if (q.startsWith('focus ') || q.startsWith('switch to ')) {
      final win =
          query.trim().replaceFirst(RegExp(r'^(focus |switch to )'), '');
      if (win.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:focus:$win',
          title: 'Focus window: $win',
          subtitle: 'Bring to foreground',
          icon: Icons.web_asset_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'focus:$win',
          keywords: const ['focus', 'window', 'switch', 'foreground'],
          dynamic: true,
        ));
      }
    }

    // "close <window>"
    if (q.startsWith('close ')) {
      final win = query.trim().substring(6).trim();
      if (win.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:close:$win',
          title: 'Close window: $win',
          subtitle: 'Send WM_CLOSE',
          icon: Icons.close_fullscreen_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'close:$win',
          keywords: const ['close', 'window', 'quit'],
          dynamic: true,
        ));
      }
    }

    // "minimize <window>" / "min <window>"
    if (q.startsWith('minimize ') || q.startsWith('min ')) {
      final win = query.trim().replaceFirst(RegExp(r'^(minimize |min )'), '');
      if (win.isNotEmpty) {
        commands.add(CommandItem(
          id: 'os:minimize:$win',
          title: 'Minimize window: $win',
          subtitle: 'Minimize to taskbar',
          icon: Icons.minimize_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'minimize:$win',
          keywords: const ['minimize', 'window', 'hide'],
          dynamic: true,
        ));
      }
    }

    // "volume <0-100>" / "vol <0-100>"
    final volMatch = RegExp(r'^vol(?:ume)?\s+(\d{1,3})$').firstMatch(q);
    if (volMatch != null) {
      final level = int.tryParse(volMatch.group(1) ?? '') ?? -1;
      if (level >= 0 && level <= 100) {
        commands.add(CommandItem(
          id: 'os:volume:$level',
          title: 'Set volume to $level%',
          subtitle: 'System master volume',
          icon: Icons.volume_up_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'volume:$level',
          keywords: const ['volume', 'sound', 'audio'],
          dynamic: true,
        ));
      }
    }

    return commands;
  }

  List<CommandItem> _staticCommands() => const [
        CommandItem(
          id: 'os:list-windows',
          title: 'List open windows',
          subtitle: 'OS Control',
          icon: Icons.window_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'list-windows',
          keywords: ['windows', 'list', 'open', 'apps', 'running'],
        ),
        CommandItem(
          id: 'os:list-processes',
          title: 'Show running processes',
          subtitle: 'OS Control',
          icon: Icons.memory_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'list-processes',
          keywords: ['processes', 'task', 'manager', 'running', 'cpu'],
        ),
        CommandItem(
          id: 'os:system-info',
          title: 'System information',
          subtitle: 'OS Control',
          icon: Icons.info_outline_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'system-info',
          keywords: ['system', 'info', 'cpu', 'ram', 'disk', 'os'],
        ),
        CommandItem(
          id: 'os:get-volume',
          title: 'Show current volume',
          subtitle: 'OS Control',
          icon: Icons.volume_up_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'get-volume',
          keywords: ['volume', 'sound', 'audio', 'speaker'],
        ),
        CommandItem(
          id: 'os:open-page',
          title: 'Open OS Control panel',
          subtitle: 'OS Control',
          icon: Icons.settings_applications_rounded,
          category: CommandCategory.os,
          actionType: CommandActionType.osControl,
          payload: 'open-page',
          keywords: [
            'os',
            'control',
            'panel',
            'system',
            'windows',
            'processes'
          ],
        ),
      ];
}
