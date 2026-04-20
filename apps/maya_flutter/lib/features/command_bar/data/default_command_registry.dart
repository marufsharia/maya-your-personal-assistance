import 'package:flutter/material.dart';

import '../domain/command_item.dart';

class DefaultCommandRegistry {
  const DefaultCommandRegistry();

  List<CommandItem> build({
    required String query,
    required List<CommandItem> staticCommands,
  }) {
    final commands = <CommandItem>[...staticCommands];
    final normalized = query.trim();

    if (normalized.isNotEmpty) {
      commands.addAll([
        CommandItem(
          id: 'web-search:$normalized',
          title: 'Search the web for "$normalized"',
          subtitle: 'Quick action',
          icon: Icons.language_rounded,
          category: CommandCategory.web,
          actionType: CommandActionType.searchWeb,
          payload: normalized,
          keywords: const ['google', 'search', 'browser', 'web'],
          dynamic: true,
        ),
        CommandItem(
          id: 'open-action:$normalized',
          title: 'Search apps and files: "$normalized"',
          subtitle: 'Quick action',
          icon: Icons.search_rounded,
          category: CommandCategory.files,
          actionType: CommandActionType.openAction,
          payload: 'search:$normalized',
          keywords: const ['files', 'apps', 'finder', 'launcher'],
          dynamic: true,
        ),
      ]);
    }

    return commands.where((command) => command.matches(query)).toList();
  }
}
