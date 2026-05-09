import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/plugin_runtime.dart';
import '../../../core/services/windows_autostart_service.dart';
import 'audio_settings_view.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.pluginRuntime});

  final PluginRuntime pluginRuntime;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

enum _PluginFilter { all, healthy, needsAttention }

enum _SettingsCategory { system, plugins, audio }

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController _searchController = TextEditingController();
  String? _selectedPluginId;
  _PluginFilter _pluginFilter = _PluginFilter.all;
  _SettingsCategory _category = _SettingsCategory.system;

  @override
  void initState() {
    super.initState();
    final entries = widget.pluginRuntime.entries;
    if (entries.isNotEmpty) {
      _selectedPluginId = entries.first.id;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.pluginRuntime,
      builder: (context, _) {
        final runtime = widget.pluginRuntime;
        final entries = _filteredEntries(runtime.entries);
        _selectedPluginId ??= entries.isNotEmpty ? entries.first.id : null;
        if (_selectedPluginId != null &&
            entries.every((entry) => entry.id != _selectedPluginId)) {
          _selectedPluginId = entries.isNotEmpty ? entries.first.id : null;
        }

        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                colorScheme.surface,
                colorScheme.surfaceContainerLowest,
                colorScheme.surfaceContainerLow.withValues(alpha: 0.78),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Settings Sidebar
              _buildSettingsSidebar(context),

              // Main Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: _category == _SettingsCategory.system
                          ? _buildSystemSettingsContent(context)
                          : _category == _SettingsCategory.plugins
                              ? _buildPluginSettingsContent(context, runtime)
                              : _buildAudioSettingsContent(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSettingsSidebar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 220,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 20),
            child: Text(
              'SETTINGS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
            ),
          ),
          _sidebarItem(
            context,
            label: 'System',
            icon: Icons.settings_rounded,
            category: _SettingsCategory.system,
          ),
          const SizedBox(height: 8),
          _sidebarItem(
            context,
            label: 'Plugins',
            icon: Icons.extension_rounded,
            category: _SettingsCategory.plugins,
          ),
          const SizedBox(height: 8),
          _sidebarItem(
            context,
            label: 'Audio',
            icon: Icons.mic_rounded,
            category: _SettingsCategory.audio,
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Maya v1.2.0',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem(
    BuildContext context, {
    required String label,
    required IconData icon,
    required _SettingsCategory category,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelected = _category == category;
    return InkWell(
      onTap: () => setState(() => _category = category),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.4)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPluginSettingsContent(
      BuildContext context, PluginRuntime runtime) {
    final entries = _filteredEntries(runtime.entries);
    final selected =
        _selectedPluginId == null ? null : runtime.getEntry(_selectedPluginId!);
    final selectedLogs = _selectedPluginId == null
        ? const <PluginRuntimeLogEvent>[]
        : runtime.logsForPlugin(_selectedPluginId!);
    final allLogs = runtime.events;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 960;
        final isTall = constraints.maxHeight >= 760;

        if (!isWide && !isTall) {
          // Mobile-style full scroll
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            children: [
              _buildHeader(context, runtime),
              const SizedBox(height: 16),
              _buildSummaryCards(runtime),
              const SizedBox(height: 20),
              _buildToolbar(context, runtime),
              const SizedBox(height: 20),
              const Text('PLUGINS',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      fontSize: 12)),
              const SizedBox(height: 12),
              SizedBox(height: 400, child: _buildPluginList(entries, runtime)),
              const SizedBox(height: 20),
              SizedBox(
                  height: 500,
                  child: _buildDetailsPane(
                      context: context,
                      selected: selected,
                      selectedLogs: selectedLogs)),
              const SizedBox(height: 20),
              SizedBox(
                  height: 300,
                  child: _buildLogPane(
                      context: context,
                      title: 'Runtime activity',
                      logs: allLogs)),
            ],
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          child: Column(
            children: [
              if (isTall) ...[
                _buildHeader(context, runtime),
                const SizedBox(height: 12),
                _buildSummaryCards(runtime),
                const SizedBox(height: 14),
                _buildToolbar(context, runtime),
              ] else
                // If short, make the top part a horizontal scroll or just a smaller vertical scroll?
                // Best to just make the whole top part scrollable if it doesn't fit.
                SizedBox(
                  height: 220,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildHeader(context, runtime),
                        const SizedBox(height: 12),
                        _buildSummaryCards(runtime),
                        const SizedBox(height: 14),
                        _buildToolbar(context, runtime),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Expanded(
                child: isWide
                    ? Row(
                        children: <Widget>[
                          Expanded(
                              flex: 5,
                              child: _buildPluginList(entries, runtime)),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 4,
                            child: _buildDetailsPane(
                                context: context,
                                selected: selected,
                                selectedLogs: selectedLogs),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 4,
                            child: _buildLogPane(
                                context: context,
                                title: 'Runtime activity',
                                logs: allLogs),
                          ),
                        ],
                      )
                    : Column(
                        children: <Widget>[
                          Expanded(
                              flex: 4,
                              child: _buildPluginList(entries, runtime)),
                          const SizedBox(height: 14),
                          Expanded(
                            flex: 4,
                            child: _buildDetailsPane(
                                context: context,
                                selected: selected,
                                selectedLogs: selectedLogs),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            flex: 4,
                            child: _buildLogPane(
                                context: context,
                                title: 'Runtime activity',
                                logs: allLogs),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryCards(PluginRuntime runtime) {
    final totalCount = runtime.entries.length;
    final enabledCount = runtime.entries.where((entry) => entry.enabled).length;
    final loadedCount = runtime.entries.where((entry) => entry.loaded).length;
    final unhealthyCount = runtime.entries
        .where((entry) =>
            entry.lastHealthCheck?.status == PluginHealthStatus.unhealthy)
        .length;
    final manifestIssues = runtime.entries
        .where((entry) => !entry.manifestExists || !entry.manifestValid)
        .length;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: <Widget>[
        _SummaryCard(
            label: 'Plugins',
            value: totalCount.toString(),
            icon: Icons.extension_rounded),
        _SummaryCard(
            label: 'Enabled',
            value: enabledCount.toString(),
            icon: Icons.toggle_on_rounded),
        _SummaryCard(
            label: 'Loaded',
            value: loadedCount.toString(),
            icon: Icons.cloud_done_rounded),
        _SummaryCard(
          label: 'Health issues',
          value: unhealthyCount.toString(),
          icon: Icons.health_and_safety_rounded,
          tone:
              unhealthyCount > 0 ? _SummaryTone.warning : _SummaryTone.success,
        ),
        _SummaryCard(
          label: 'Manifest issues',
          value: manifestIssues.toString(),
          icon: Icons.description_outlined,
          tone:
              manifestIssues > 0 ? _SummaryTone.warning : _SummaryTone.neutral,
        ),
      ],
    );
  }

  Widget _buildAudioSettingsContent(BuildContext context) {
    return const AudioSettingsView();
  }

  Widget _buildSystemSettingsContent(BuildContext context) {
    return _SystemSettingsView();
  }

  Widget _buildHeader(BuildContext context, PluginRuntime runtime) {
    final colorScheme = Theme.of(context).colorScheme;
    final lastEvent = runtime.events.isNotEmpty ? runtime.events.first : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: <Color>[
            colorScheme.primary.withValues(alpha: 0.12),
            colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
            colorScheme.surface.withValues(alpha: 0.95),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Settings Center',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Manage core runtime behavior, plugin availability, and diagnostics from one place.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _statusChip(
                      context,
                      runtime.isLoading ? 'Loading runtime' : 'Runtime ready',
                      runtime.isLoading
                          ? Icons.hourglass_top_rounded
                          : Icons.check_circle_rounded,
                      runtime.isLoading
                          ? colorScheme.tertiary
                          : colorScheme.primary,
                    ),
                    _statusChip(
                      context,
                      '${runtime.entries.where((entry) => entry.enabled).length} enabled',
                      Icons.toggle_on_rounded,
                      colorScheme.primary,
                    ),
                    _statusChip(
                      context,
                      '${runtime.entries.where((entry) => entry.loaded).length} loaded',
                      Icons.cloud_done_rounded,
                      colorScheme.secondary,
                    ),
                    if (lastEvent != null)
                      _statusChip(
                        context,
                        lastEvent.action,
                        Icons.timeline_rounded,
                        colorScheme.tertiary,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => runtime.probeHealth(),
                icon: const Icon(Icons.health_and_safety_rounded),
                label: const Text('Probe health'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: runtime.load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reload registry'),
              ),
              const SizedBox(height: 8),
              Text(
                'Updated ${runtime.events.isEmpty ? 'just now' : _formatDate(runtime.events.first.timestamp)}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, PluginRuntime runtime) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 420,
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search plugins, paths, diagnostics, errors',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
          ),
          FilterChip(
            selected: _pluginFilter == _PluginFilter.all,
            label: const Text('All'),
            onSelected: (_) =>
                setState(() => _pluginFilter = _PluginFilter.all),
          ),
          FilterChip(
            selected: _pluginFilter == _PluginFilter.healthy,
            label: const Text('Healthy only'),
            onSelected: (_) =>
                setState(() => _pluginFilter = _PluginFilter.healthy),
          ),
          FilterChip(
            selected: _pluginFilter == _PluginFilter.needsAttention,
            label: const Text('Needs attention'),
            onSelected: (_) =>
                setState(() => _pluginFilter = _PluginFilter.needsAttention),
          ),
          const SizedBox(width: 16),
          OutlinedButton.icon(
            onPressed: runtime.clearLogs,
            icon: const Icon(Icons.clear_all_rounded),
            label: const Text('Clear logs'),
          ),
        ],
      ),
    );
  }

  Widget _buildPluginList(
      List<PluginRuntimeEntry> entries, PluginRuntime runtime) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: <Widget>[
                Text(
                  'Plugins',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                Text(
                  '${entries.length}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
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
                      final health =
                          entry.lastHealthCheck?.status.name ?? 'unknown';
                      final subtitle = entry.error != null
                          ? entry.error!
                          : '${entry.path} · Health: $health';

                      return InkWell(
                        onTap: () =>
                            setState(() => _selectedPluginId = entry.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          color: selected
                              ? colorScheme.secondaryContainer
                                  .withValues(alpha: 0.38)
                              : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 10,
                                height: 10,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  color: _statusColor(entry),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      entry.name,
                                      style: TextStyle(
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: <Widget>[
                                        _miniChip(
                                          context,
                                          entry.enabled
                                              ? 'Enabled'
                                              : 'Disabled',
                                          entry.enabled
                                              ? colorScheme.primaryContainer
                                              : colorScheme
                                                  .surfaceContainerHighest,
                                        ),
                                        _miniChip(
                                          context,
                                          entry.loaded ? 'Loaded' : 'Unloaded',
                                          entry.loaded
                                              ? colorScheme.tertiaryContainer
                                              : colorScheme
                                                  .surfaceContainerHighest,
                                        ),
                                        if (!entry.manifestExists ||
                                            !entry.manifestValid)
                                          _miniChip(
                                            context,
                                            'Manifest issue',
                                            colorScheme.errorContainer,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Switch.adaptive(
                                value: entry.enabled,
                                onChanged: (value) {
                                  runtime.setEnabled(entry.id, value);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsPane({
    required BuildContext context,
    required PluginRuntimeEntry? selected,
    required List<PluginRuntimeLogEvent> selectedLogs,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: selected == null
          ? const Center(child: Text('Select a plugin to inspect details.'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Plugin details',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              selected.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                      color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      _statusChip(
                        context,
                        selected.enabled ? 'Enabled' : 'Disabled',
                        selected.enabled
                            ? Icons.toggle_on_rounded
                            : Icons.toggle_off_rounded,
                        selected.enabled
                            ? colorScheme.primary
                            : colorScheme.outline,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _detailRow('Name', selected.name),
                        _detailRow('ID', selected.id),
                        _detailRow('Path', selected.path),
                        _detailRow('Entry', selected.entryPoint ?? '-'),
                        _detailRow('Version', selected.version ?? '-'),
                        _detailRow('Loaded', selected.loaded ? 'Yes' : 'No'),
                        _detailRow(
                          'Health',
                          selected.lastHealthCheck == null
                              ? 'Unknown'
                              : '${selected.lastHealthCheck!.status.name} · ${selected.lastHealthCheck!.message}',
                        ),
                        _detailRow(
                          'Last probe',
                          selected.lastHealthCheck == null
                              ? '-'
                              : _formatDate(
                                  selected.lastHealthCheck!.checkedAt),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Diagnostics',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        if (selected.diagnostics.isEmpty)
                          const Center(
                              child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Text('No diagnostics available.'),
                          ))
                        else
                          ...selected.diagnostics.map((diagnostic) {
                            return Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: colorScheme.outlineVariant,
                                ),
                              ),
                              child: Text(diagnostic),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                SizedBox(
                  height: 160,
                  child: _buildLogPane(
                    context: context,
                    title: 'Plugin events',
                    logs: selectedLogs,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLogPane({
    required BuildContext context,
    required String title,
    required List<PluginRuntimeLogEvent> logs,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                Text(
                  '${logs.length}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: logs.isEmpty
                  ? const Center(child: Text('No log events yet.'))
                  : ListView.separated(
                      itemCount: logs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final event = logs[index];
                        final prefix = event.pluginId == null
                            ? ''
                            : '[${event.pluginId}] ';
                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(10),
                            border:
                                Border.all(color: colorScheme.outlineVariant),
                          ),
                          child: Text(
                            '${_formatDate(event.timestamp)}  ${event.action}\n$prefix${event.detail}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(
    BuildContext context,
    String label,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }

  Widget _miniChip(BuildContext context, String label, Color background) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  List<PluginRuntimeEntry> _filteredEntries(List<PluginRuntimeEntry> entries) {
    final query = _searchController.text.trim().toLowerCase();
    return entries.where((entry) {
      final matchesFilter = switch (_pluginFilter) {
        _PluginFilter.all => true,
        _PluginFilter.healthy =>
          entry.lastHealthCheck?.status == PluginHealthStatus.healthy,
        _PluginFilter.needsAttention => !entry.manifestExists ||
            !entry.manifestValid ||
            !entry.enabled ||
            entry.lastHealthCheck?.status == PluginHealthStatus.degraded ||
            entry.lastHealthCheck?.status == PluginHealthStatus.unhealthy,
      };
      if (!matchesFilter) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final haystack = <String>[
        entry.id,
        entry.name,
        entry.path,
        entry.entryPoint ?? '',
        entry.version ?? '',
        entry.error ?? '',
        ...entry.diagnostics,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList(growable: false);
  }

  Color _statusColor(PluginRuntimeEntry entry) {
    final status = entry.lastHealthCheck?.status;
    switch (status) {
      case PluginHealthStatus.healthy:
        return Theme.of(context).colorScheme.primary;
      case PluginHealthStatus.degraded:
        return Theme.of(context).colorScheme.tertiary;
      case PluginHealthStatus.unhealthy:
        return Theme.of(context).colorScheme.error;
      case PluginHealthStatus.unknown:
      case null:
        return Theme.of(context).colorScheme.outline;
    }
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

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    this.tone = _SummaryTone.neutral,
  });

  final String label;
  final String value;
  final IconData icon;
  final _SummaryTone tone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final accent = switch (tone) {
      _SummaryTone.neutral => colorScheme.primary,
      _SummaryTone.success => const Color(0xFF1B7F4B),
      _SummaryTone.warning => colorScheme.tertiary,
    };

    return Container(
      width: 156,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: accent),
              const Spacer(),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

/// System Settings View - Manages Windows integration settings
class _SystemSettingsView extends StatefulWidget {
  @override
  State<_SystemSettingsView> createState() => _SystemSettingsViewState();
}

class _SystemSettingsViewState extends State<_SystemSettingsView> {
  late final SharedPreferences _prefs;
  bool _autoStartEnabled = false;
  bool _minimizeToTray = true;
  bool _startMinimized = false;
  bool _showTrayIcon = true;
  bool _loading = true;

  final _autoStartService = WindowsAutoStartService();

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();

      // Load settings from registry and preferences
      final autoStartEnabled = await _autoStartService.isEnabled();
      final minimizeToTray = _prefs.getBool('minimize_to_tray') ?? true;
      final startMinimized = _prefs.getBool('start_minimized') ?? false;
      final showTrayIcon = _prefs.getBool('show_tray_icon') ?? true;

      if (mounted) {
        setState(() {
          _autoStartEnabled = autoStartEnabled;
          _minimizeToTray = minimizeToTray;
          _startMinimized = startMinimized;
          _showTrayIcon = showTrayIcon;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('SystemSettings: Error initializing: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleAutoStart(bool value) async {
    try {
      if (value) {
        final success = await _autoStartService.enable();
        if (!success) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Failed to enable auto-start')),
            );
          }
          return;
        }
      } else {
        final success = await _autoStartService.disable();
        if (!success) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Failed to disable auto-start')),
            );
          }
          return;
        }
      }
      if (mounted) {
        setState(() => _autoStartEnabled = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'Auto-start enabled (app will launch on Windows startup)'
                  : 'Auto-start disabled',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('SystemSettings: Error toggling auto-start: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _toggleMinimizeToTray(bool value) async {
    try {
      await _prefs.setBool('minimize_to_tray', value);
      if (mounted) {
        setState(() => _minimizeToTray = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'Close button will minimize to tray'
                  : 'Close button will exit app',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('SystemSettings: Error toggling minimize to tray: $e');
    }
  }

  Future<void> _toggleStartMinimized(bool value) async {
    try {
      await _prefs.setBool('start_minimized', value);
      if (mounted) {
        setState(() => _startMinimized = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value
                  ? 'App will launch minimized to tray'
                  : 'App will launch with window visible',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('SystemSettings: Error toggling start minimized: $e');
    }
  }

  Future<void> _toggleShowTrayIcon(bool value) async {
    try {
      await _prefs.setBool('show_tray_icon', value);
      if (mounted) {
        setState(() => _showTrayIcon = value);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value ? 'Tray icon enabled' : 'Tray icon will be hidden',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('SystemSettings: Error toggling tray icon: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      children: [
        // Header
        Text(
          'System Settings',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          'Manage Windows integration and system behavior',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 24),

        // Windows Integration Section
        Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Icon(Icons.window_rounded, color: cs.primary),
                    const SizedBox(width: 12),
                    Text(
                      'Windows Integration',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              _SettingsTile(
                title: 'Launch on Windows Startup',
                subtitle: 'Automatically start Maya when Windows boots',
                icon: Icons.schedule_rounded,
                value: _autoStartEnabled,
                onChanged: _toggleAutoStart,
              ),
              _SettingsTile(
                title: 'Minimize to Tray on Close',
                subtitle: 'Clicking close button hides app to system tray',
                icon: Icons.visibility_off_rounded,
                value: _minimizeToTray,
                onChanged: _toggleMinimizeToTray,
              ),
              _SettingsTile(
                title: 'Start Minimized to Tray',
                subtitle: 'Launch app hidden (only show in system tray)',
                icon: Icons.hide_source_rounded,
                value: _startMinimized,
                onChanged: _toggleStartMinimized,
              ),
              _SettingsTile(
                title: 'Show System Tray Icon',
                subtitle: 'Display icon in Windows notification area',
                icon: Icons.notification_important_rounded,
                value: _showTrayIcon,
                onChanged: _toggleShowTrayIcon,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Info Section
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.primary.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_rounded, color: cs.primary),
                  const SizedBox(width: 12),
                  Text(
                    'About',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Maya v0.1.0 - Your Personal Assistant',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Advanced system integration with Windows auto-start and system tray support.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final Function(bool) onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: value
              ? cs.primary.withValues(alpha: 0.1)
              : cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 20,
          color: value ? cs.primary : cs.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }
}

enum _SummaryTone { neutral, success, warning }
