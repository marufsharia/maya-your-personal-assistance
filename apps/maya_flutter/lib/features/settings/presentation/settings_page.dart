import 'package:flutter/material.dart';

import '../../../core/services/plugin_runtime.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.pluginRuntime});

  final PluginRuntime pluginRuntime;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _selectedPluginId;

  @override
  void initState() {
    super.initState();
    final entries = widget.pluginRuntime.entries;
    if (entries.isNotEmpty) {
      _selectedPluginId = entries.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.pluginRuntime,
      builder: (context, _) {
        final runtime = widget.pluginRuntime;
        final entries = runtime.entries;
        _selectedPluginId ??= entries.isNotEmpty ? entries.first.id : null;
        if (_selectedPluginId != null &&
            entries.every((entry) => entry.id != _selectedPluginId)) {
          _selectedPluginId = entries.isNotEmpty ? entries.first.id : null;
        }

        final selected = _selectedPluginId == null
            ? null
            : runtime.getEntry(_selectedPluginId!);
        final selectedLogs = _selectedPluginId == null
            ? const <PluginRuntimeLogEvent>[]
            : runtime.logsForPlugin(_selectedPluginId!);
        final allLogs = runtime.events;

        final isDesktop = MediaQuery.sizeOf(context).width >= 1100;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Plugin Runtime',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(width: 4),
                if (runtime.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                OutlinedButton.icon(
                  onPressed: () => runtime.probeHealth(),
                  icon: const Icon(Icons.health_and_safety_rounded),
                  label: const Text('Probe Health'),
                ),
                OutlinedButton.icon(
                  onPressed: runtime.load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reload'),
                ),
                OutlinedButton.icon(
                  onPressed: runtime.clearLogs,
                  icon: const Icon(Icons.clear_all_rounded),
                  label: const Text('Clear Logs'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: isDesktop
                  ? Row(
                      children: [
                        Expanded(
                            flex: 5, child: _buildPluginList(entries, runtime)),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: _buildDetailsPane(
                            context: context,
                            selected: selected,
                            selectedLogs: selectedLogs,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: _buildLogPane(
                            context: context,
                            title: 'Runtime Logs',
                            logs: allLogs,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(
                            flex: 3, child: _buildPluginList(entries, runtime)),
                        const SizedBox(height: 12),
                        Expanded(
                          flex: 3,
                          child: _buildDetailsPane(
                            context: context,
                            selected: selected,
                            selectedLogs: selectedLogs,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(
                          flex: 3,
                          child: _buildLogPane(
                            context: context,
                            title: 'Runtime Logs',
                            logs: allLogs,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPluginList(
      List<PluginRuntimeEntry> entries, PluginRuntime runtime) {
    return Card(
      child: entries.isEmpty
          ? const Center(
              child: Text('No plugins found in registry.'),
            )
          : ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final entry = entries[index];
                final selected = entry.id == _selectedPluginId;
                final health = entry.lastHealthCheck?.status.name ?? 'unknown';
                final subtitle = entry.error != null
                    ? 'Error: ${entry.error}'
                    : 'Health: $health';

                return Material(
                  color: selected
                      ? Theme.of(context)
                          .colorScheme
                          .secondaryContainer
                          .withValues(alpha: 0.35)
                      : Colors.transparent,
                  child: ListTile(
                    onTap: () => setState(() => _selectedPluginId = entry.id),
                    leading: Icon(
                      entry.loaded
                          ? Icons.extension_rounded
                          : Icons.extension_off_rounded,
                    ),
                    title: Text(entry.name),
                    subtitle: Text(subtitle),
                    trailing: Switch.adaptive(
                      value: entry.enabled,
                      onChanged: (value) {
                        runtime.setEnabled(entry.id, value);
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildDetailsPane({
    required BuildContext context,
    required PluginRuntimeEntry? selected,
    required List<PluginRuntimeLogEvent> selectedLogs,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: selected == null
            ? const Center(child: Text('Select a plugin to inspect details.'))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Plugin Details',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  _detailRow('Name', selected.name),
                  _detailRow('ID', selected.id),
                  _detailRow('Path', selected.path),
                  _detailRow('Entry', selected.entryPoint ?? '-'),
                  _detailRow('Version', selected.version ?? '-'),
                  _detailRow('Enabled', selected.enabled ? 'Yes' : 'No'),
                  _detailRow('Loaded', selected.loaded ? 'Yes' : 'No'),
                  _detailRow(
                    'Health',
                    selected.lastHealthCheck == null
                        ? 'Unknown'
                        : '${selected.lastHealthCheck!.status.name} - ${selected.lastHealthCheck!.message}',
                  ),
                  _detailRow(
                    'Last Probe',
                    selected.lastHealthCheck == null
                        ? '-'
                        : _formatDate(selected.lastHealthCheck!.checkedAt),
                  ),
                  const SizedBox(height: 8),
                  Text('Diagnostics',
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 6),
                  Expanded(
                    child: selected.diagnostics.isEmpty
                        ? const Text('No diagnostics available.')
                        : ListView.builder(
                            itemCount: selected.diagnostics.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('- ${selected.diagnostics[index]}'),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 130,
                    child: _buildLogPane(
                      context: context,
                      title: 'Plugin Events',
                      logs: selectedLogs,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLogPane({
    required BuildContext context,
    required String title,
    required List<PluginRuntimeLogEvent> logs,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Expanded(
              child: logs.isEmpty
                  ? const Center(child: Text('No log events yet.'))
                  : ListView.separated(
                      itemCount: logs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final event = logs[index];
                        final prefix = event.pluginId == null
                            ? ''
                            : '[${event.pluginId}] ';
                        return Text(
                          '${_formatDate(event.timestamp)}  ${event.action}\n$prefix${event.detail}',
                          style: Theme.of(context).textTheme.bodySmall,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    final second = local.second.toString().padLeft(2, '0');
    return '$month/$day $hour:$minute:$second';
  }
}
