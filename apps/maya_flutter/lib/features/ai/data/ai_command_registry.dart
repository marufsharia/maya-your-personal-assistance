/// R8: AI Command Registry
///
/// Generates dynamic CommandItems for AI operations from the command palette.
library;

import 'package:flutter/material.dart';

import '../../command_bar/domain/command_item.dart';

class AiCommandRegistry {
  const AiCommandRegistry();

  List<CommandItem> build(String query) {
    final q = query.trim();
    final ql = q.toLowerCase();
    final commands = <CommandItem>[];

    // Static AI commands always shown when query matches
    for (final cmd in _staticCommands()) {
      if (cmd.matches(query)) commands.add(cmd);
    }

    if (q.isEmpty) return commands;

    // "ask <anything>" → free-form AI query
    if (ql.startsWith('ask ') || ql.startsWith('ai ') || ql.startsWith('? ')) {
      final prompt = q.replaceFirst(RegExp(r'^(ask |ai |\? )'), '');
      if (prompt.isNotEmpty) {
        commands.add(CommandItem(
          id: 'ai:ask:$prompt',
          title: 'Ask AI: $prompt',
          subtitle: 'Free-form AI query',
          icon: Icons.auto_awesome_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'ask:$prompt',
          keywords: const ['ai', 'ask', 'chat', 'gpt', 'gemini'],
          dynamic: true,
        ));
      }
    }

    // "rewrite <text>" → rewrite with default tone
    if (ql.startsWith('rewrite ') || ql.startsWith('rw ')) {
      final text = q.replaceFirst(RegExp(r'^(rewrite |rw )'), '');
      if (text.isNotEmpty) {
        commands.add(CommandItem(
          id: 'ai:rewrite:$text',
          title: 'Rewrite: $text',
          subtitle: 'AI rewrite (improve tone)',
          icon: Icons.edit_note_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'rewrite:$text',
          keywords: const ['rewrite', 'improve', 'edit', 'ai'],
          dynamic: true,
        ));
      }
    }

    // "summarize <text>" / "sum <text>"
    if (ql.startsWith('summarize ') ||
        ql.startsWith('sum ') ||
        ql.startsWith('tldr ')) {
      final text = q.replaceFirst(RegExp(r'^(summarize |sum |tldr )'), '');
      if (text.isNotEmpty) {
        commands.add(CommandItem(
          id: 'ai:summarize:$text',
          title: 'Summarize: $text',
          subtitle: 'AI summarization',
          icon: Icons.compress_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'summarize:$text',
          keywords: const ['summarize', 'tldr', 'shorten', 'ai'],
          dynamic: true,
        ));
      }
    }

    // "translate <text> to <lang>" or "tr <text>"
    if (ql.startsWith('translate ') || ql.startsWith('tr ')) {
      final text = q.replaceFirst(RegExp(r'^(translate |tr )'), '');
      if (text.isNotEmpty) {
        // Try to parse "to <lang>" suffix
        final toMatch = RegExp(r'^(.+?)\s+to\s+(\w+)$', caseSensitive: false)
            .firstMatch(text);
        final payload = toMatch != null
            ? 'translate:${toMatch.group(1)}:${toMatch.group(2)}'
            : 'translate:$text:en';
        commands.add(CommandItem(
          id: 'ai:translate:$text',
          title: 'Translate: $text',
          subtitle: 'AI translation',
          icon: Icons.translate_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: payload,
          keywords: const ['translate', 'language', 'ai'],
          dynamic: true,
        ));
      }
    }

    // "formal <text>" / "casual <text>" → rewrite with tone
    for (final tone in ['formal', 'casual', 'professional', 'friendly']) {
      if (ql.startsWith('$tone ')) {
        final text = q.substring(tone.length + 1).trim();
        if (text.isNotEmpty) {
          commands.add(CommandItem(
            id: 'ai:rewrite-$tone:$text',
            title: '${tone[0].toUpperCase()}${tone.substring(1)}: $text',
            subtitle: 'AI rewrite ($tone tone)',
            icon: Icons.tune_rounded,
            category: CommandCategory.ai,
            actionType: CommandActionType.aiQuery,
            payload: 'rewrite-$tone:$text',
            keywords: ['rewrite', tone, 'ai', 'tone'],
            dynamic: true,
          ));
        }
      }
    }

    return commands;
  }

  List<CommandItem> _staticCommands() => const [
        CommandItem(
          id: 'ai:open-page',
          title: 'Open AI assistant',
          subtitle: 'AI',
          icon: Icons.auto_awesome_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'open-page',
          keywords: ['ai', 'assistant', 'chat', 'gpt', 'gemini', 'open'],
        ),
        CommandItem(
          id: 'ai:clipboard-rewrite',
          title: 'Rewrite clipboard content',
          subtitle: 'AI · uses current clipboard',
          icon: Icons.edit_note_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'rewrite-clipboard',
          keywords: ['rewrite', 'clipboard', 'ai', 'improve'],
        ),
        CommandItem(
          id: 'ai:clipboard-summarize',
          title: 'Summarize clipboard content',
          subtitle: 'AI · uses current clipboard',
          icon: Icons.compress_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'summarize-clipboard',
          keywords: ['summarize', 'clipboard', 'ai', 'tldr'],
        ),
        CommandItem(
          id: 'ai:clipboard-translate',
          title: 'Translate clipboard to English',
          subtitle: 'AI · uses current clipboard',
          icon: Icons.translate_rounded,
          category: CommandCategory.ai,
          actionType: CommandActionType.aiQuery,
          payload: 'translate-clipboard:en',
          keywords: ['translate', 'clipboard', 'ai', 'english'],
        ),
      ];
}
