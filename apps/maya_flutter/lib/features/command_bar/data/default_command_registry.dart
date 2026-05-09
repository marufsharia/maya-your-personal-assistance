import 'package:flutter/material.dart';

import '../domain/command_item.dart';
import '../../os_control/data/os_command_registry.dart';
import '../../ai/data/ai_command_registry.dart';

class DefaultCommandRegistry {
  const DefaultCommandRegistry();

  static const _osRegistry = OsCommandRegistry();
  static const _aiRegistry = AiCommandRegistry();

  List<CommandItem> build({
    required String query,
    required List<CommandItem> staticCommands,
  }) {
    final commands = <CommandItem>[...staticCommands];
    final normalized = query.trim();

    // OS commands (dynamic + static)
    commands.addAll(_osRegistry.build(query));

    // AI commands (dynamic + static)
    commands.addAll(_aiRegistry.build(query));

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
          actionType: CommandActionType.systemSearch,
          payload: 'search:$normalized',
          keywords: const ['files', 'apps', 'finder', 'launcher'],
          dynamic: true,
        ),
      ]);
    }

    // Deduplicate by id, preserving order
    final seen = <String>{};
    return commands
        .where((c) => seen.add(c.id))
        .where((c) => c.matches(query))
        .toList();
  }
}
