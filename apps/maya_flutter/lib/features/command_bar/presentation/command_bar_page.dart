import 'package:flutter/material.dart';

class CommandBarPage extends StatelessWidget {
  const CommandBarPage({super.key, required this.onOpenCommandBar});

  final VoidCallback onOpenCommandBar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Command Bar',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Keyboard-first launcher for actions, navigation, web search, and quick tasks.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('Ctrl + Space to open')),
                    Chip(label: Text('Type to filter commands')),
                    Chip(label: Text('Enter to execute')),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: onOpenCommandBar,
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Open Command Bar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
