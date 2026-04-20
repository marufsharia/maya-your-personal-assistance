import 'package:flutter/material.dart';

import '../../data/default_command_registry.dart';
import '../../domain/command_item.dart';

class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.staticCommands,
    required this.registry,
  });

  final List<CommandItem> staticCommands;
  final DefaultCommandRegistry registry;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late List<CommandItem> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered =
        widget.registry.build(query: '', staticCommands: widget.staticCommands);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {
      _filtered = widget.registry.build(
        query: value,
        staticCommands: widget.staticCommands,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isWide ? 120 : 16,
        vertical: isWide ? 80 : 24,
      ),
      child: SizedBox(
        width: isWide ? 860 : double.infinity,
        height: isWide ? 560 : 500,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                onChanged: _onQueryChanged,
                onSubmitted: (_) {
                  if (_filtered.isNotEmpty) {
                    Navigator.of(context).pop(_filtered.first);
                  }
                },
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Type a command, app, action, or web search',
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _filtered.isEmpty
                  ? const Center(child: Text('No matching command found.'))
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemBuilder: (context, index) {
                        final item = _filtered[index];
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            child: Icon(item.icon, size: 18),
                          ),
                          title: Text(item.title),
                          subtitle: Text(item.subtitle),
                          onTap: () => Navigator.of(context).pop(item),
                        );
                      },
                      separatorBuilder: (_, __) => const SizedBox(height: 2),
                      itemCount: _filtered.length,
                    ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Text('Enter: run command'),
                  Spacer(),
                  Text('Esc: close'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
