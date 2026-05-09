import 'package:flutter/material.dart';

enum CommandCategory { navigation, app, files, web, os, ai }

enum CommandActionType {
  navigate,
  searchWeb,
  openAction,
  systemSearch,
  osControl,
  aiQuery,
}

class CommandItem {
  const CommandItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.category,
    required this.actionType,
    required this.payload,
    this.keywords = const <String>[],
    this.dynamic = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final CommandCategory category;
  final CommandActionType actionType;
  final String payload;
  final List<String> keywords;
  final bool dynamic;

  bool matches(String query) {
    if (query.trim().isEmpty) {
      return true;
    }

    final normalized = query.toLowerCase().trim();
    return title.toLowerCase().contains(normalized) ||
        subtitle.toLowerCase().contains(normalized) ||
        keywords.any((k) => k.toLowerCase().contains(normalized));
  }
}
