/// R7: OS Control Page
///
/// Full-featured UI for window management, process listing,
/// shell command execution, volume control, and system info.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/os_control_service.dart';

class OsControlPage extends StatefulWidget {
  const OsControlPage({super.key});

  @override
  State<OsControlPage> createState() => _OsControlPageState();
}

class _OsControlPageState extends State<OsControlPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _os = OsControlService.instance;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.settings_applications_rounded,
                    color: cs.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Text('OS Control',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
            ],
          ),
        ),
        // Tabs
        TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(icon: Icon(Icons.window_rounded, size: 16), text: 'Windows'),
            Tab(icon: Icon(Icons.memory_rounded, size: 16), text: 'Processes'),
            Tab(icon: Icon(Icons.apps_rounded, size: 16), text: 'Apps'),
            Tab(icon: Icon(Icons.terminal_rounded, size: 16), text: 'Shell'),
            Tab(
                icon: Icon(Icons.info_outline_rounded, size: 16),
                text: 'System'),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _WindowsTab(os: _os),
              _ProcessesTab(os: _os),
              _AppsTab(os: _os),
              _ShellTab(os: _os),
              _SystemTab(os: _os),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Windows Tab ───────────────────────────────────────────────────────────────

class _WindowsTab extends StatefulWidget {
  const _WindowsTab({required this.os});
  final OsControlService os;

  @override
  State<_WindowsTab> createState() => _WindowsTabState();
}

class _WindowsTabState extends State<_WindowsTab> {
  List<WindowInfo> _windows = [];
  bool _loading = false;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() => _loading = true);
    final result = widget.os.listWindows();
    setState(() {
      _windows = result;
      _loading = false;
    });
  }

  List<WindowInfo> get _filtered => _filter.isEmpty
      ? _windows
      : _windows
          .where((w) => w.title.toLowerCase().contains(_filter.toLowerCase()))
          .toList();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter windows…',
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: _refresh,
              child: const Icon(Icons.refresh_rounded, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_filtered.isEmpty)
          Expanded(
            child: Center(
              child: Text('No windows found',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: _filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) =>
                  _WindowTile(window: _filtered[i], os: widget.os),
            ),
          ),
      ],
    );
  }
}

class _WindowTile extends StatelessWidget {
  const _WindowTile({required this.window, required this.os});
  final WindowInfo window;
  final OsControlService os;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.window_rounded, size: 16, color: cs.primary),
      ),
      title: Text(window.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text('PID ${window.pid}',
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _IconAction(
            icon: Icons.open_in_new_rounded,
            tooltip: 'Focus',
            onTap: () {
              os.focusWindow(window.title);
              _snack(context, 'Focused "${window.title}"');
            },
          ),
          _IconAction(
            icon: Icons.minimize_rounded,
            tooltip: 'Minimize',
            onTap: () {
              os.minimizeWindow(window.title);
              _snack(context, 'Minimized "${window.title}"');
            },
          ),
          _IconAction(
            icon: Icons.crop_square_rounded,
            tooltip: 'Maximize',
            onTap: () {
              os.maximizeWindow(window.title);
              _snack(context, 'Maximized "${window.title}"');
            },
          ),
          _IconAction(
            icon: Icons.close_rounded,
            tooltip: 'Close',
            color: Theme.of(context).colorScheme.error,
            onTap: () => _confirmClose(context),
          ),
        ],
      ),
      dense: true,
    );
  }

  void _confirmClose(BuildContext context) {
    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Close window?'),
        content: Text('Send WM_CLOSE to "${window.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Close'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        os.closeWindow(window.title);
        if (context.mounted) _snack(context, 'Closed "${window.title}"');
      }
    });
  }
}

// ── Processes Tab ─────────────────────────────────────────────────────────────

class _ProcessesTab extends StatefulWidget {
  const _ProcessesTab({required this.os});
  final OsControlService os;

  @override
  State<_ProcessesTab> createState() => _ProcessesTabState();
}

class _ProcessesTabState extends State<_ProcessesTab> {
  List<ProcessInfo> _processes = [];
  bool _loading = false;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() => _loading = true);
    final result = widget.os.getRunningProcesses();
    setState(() {
      _processes = (result.toList())..sort((a, b) => a.name.compareTo(b.name));
      _loading = false;
    });
  }

  List<ProcessInfo> get _filtered => _filter.isEmpty
      ? _processes
      : _processes
          .where((p) => p.name.toLowerCase().contains(_filter.toLowerCase()))
          .toList();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Filter processes…',
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: _refresh,
              child: const Icon(Icons.refresh_rounded, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else
          Expanded(
            child: ListView.separated(
              itemCount: _filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final p = _filtered[i];
                return ListTile(
                  leading: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.memory_rounded,
                        size: 16, color: cs.onSurfaceVariant),
                  ),
                  title: Text(p.name,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('PID ${p.pid} · ${p.threads} threads',
                      style:
                          TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  trailing: _IconAction(
                    icon: Icons.cancel_rounded,
                    tooltip: 'Kill process',
                    color: cs.error,
                    onTap: () => _confirmKill(context, p),
                  ),
                  dense: true,
                );
              },
            ),
          ),
      ],
    );
  }

  void _confirmKill(BuildContext context, ProcessInfo p) {
    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kill process?'),
        content: Text('Terminate "${p.name}" (PID ${p.pid})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kill'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true) {
        widget.os.killProcess(p.name);
        if (context.mounted) {
          _snack(context, 'Killed "${p.name}"');
          _refresh();
        }
      }
    });
  }
}

// ── Shell Tab ─────────────────────────────────────────────────────────────────

class _ShellTab extends StatefulWidget {
  const _ShellTab({required this.os});
  final OsControlService os;

  @override
  State<_ShellTab> createState() => _ShellTabState();
}

class _ShellTabState extends State<_ShellTab> {
  final _cmdCtrl = TextEditingController();
  final _focusNode = FocusNode();
  final _history = <_ShellEntry>[];
  bool _running = false;

  @override
  void dispose() {
    _cmdCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _run() {
    final cmd = _cmdCtrl.text.trim();
    if (cmd.isEmpty) return;
    setState(() => _running = true);
    final result = widget.os.runCommand(cmd);
    setState(() {
      _history.insert(0, _ShellEntry(command: cmd, result: result));
      _running = false;
      _cmdCtrl.clear();
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Input row
        Row(
          children: [
            Text('\$',
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: cs.primary)),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _cmdCtrl,
                focusNode: _focusNode,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'Enter command…',
                  isDense: true,
                ),
                onSubmitted: (_) => _run(),
                textInputAction: TextInputAction.send,
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _running ? null : _run,
              child: _running
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Run'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_history.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.terminal_rounded,
                      size: 40,
                      color: cs.onSurfaceVariant.withValues(alpha: 0.3)),
                  const SizedBox(height: 8),
                  Text('Run a command to see output',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              itemCount: _history.length,
              itemBuilder: (_, i) =>
                  _ShellResultCard(entry: _history[i], cs: cs),
            ),
          ),
      ],
    );
  }
}

class _ShellEntry {
  final String command;
  final CommandResult result;
  _ShellEntry({required this.command, required this.result});
}

class _ShellResultCard extends StatelessWidget {
  const _ShellResultCard({required this.entry, required this.cs});
  final _ShellEntry entry;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final ok = entry.result.succeeded;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: ok ? cs.outlineVariant : cs.error.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Command header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              children: [
                Icon(Icons.chevron_right_rounded, size: 14, color: cs.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(entry.command,
                      style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: ok
                        ? const Color(0xFF059669).withValues(alpha: 0.12)
                        : cs.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'exit ${entry.result.exitCode}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: ok ? const Color(0xFF059669) : cs.error,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => Clipboard.setData(
                      ClipboardData(text: entry.result.stdout)),
                  child: Icon(Icons.copy_rounded,
                      size: 14, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          // Output
          if (entry.result.stdout.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                entry.result.stdout,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          if (entry.result.stderr.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: SelectableText(
                entry.result.stderr,
                style: TextStyle(
                    fontFamily: 'monospace', fontSize: 12, color: cs.error),
              ),
            ),
        ],
      ),
    );
  }
}

// ── System Tab ────────────────────────────────────────────────────────────────

class _SystemTab extends StatefulWidget {
  const _SystemTab({required this.os});
  final OsControlService os;

  @override
  State<_SystemTab> createState() => _SystemTabState();
}

class _SystemTabState extends State<_SystemTab> {
  SystemInfo? _info;
  int? _volume;
  bool _loading = true;
  final _volCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _volCtrl.dispose();
    super.dispose();
  }

  void _load() {
    setState(() => _loading = true);
    final info = widget.os.getSystemInfo();
    final vol = widget.os.getVolume();
    setState(() {
      _info = info;
      _volume = vol;
      if (vol != null) _volCtrl.text = vol.toString();
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // System info card
          if (_info != null) ...[
            _SectionLabel(
                label: 'System', icon: Icons.computer_rounded, cs: cs),
            const SizedBox(height: 8),
            _InfoGrid(info: _info!, cs: cs),
            const SizedBox(height: 20),
          ],
          // Volume control
          _SectionLabel(label: 'Volume', icon: Icons.volume_up_rounded, cs: cs),
          const SizedBox(height: 8),
          _VolumeControl(
            volume: _volume,
            controller: _volCtrl,
            os: widget.os,
            onChanged: (v) => setState(() => _volume = v),
          ),
          const SizedBox(height: 20),
          // Quick launch
          _SectionLabel(
              label: 'Quick Launch', icon: Icons.rocket_launch_rounded, cs: cs),
          const SizedBox(height: 8),
          _QuickLaunchGrid(os: widget.os),
        ],
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.info, required this.cs});
  final SystemInfo info;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('OS', info.osVersion.isNotEmpty ? info.osVersion : info.os),
      ('Architecture', info.arch),
      ('CPU Cores', '${info.cpuCores}'),
      ('RAM', '${(info.totalRamMb / 1024).toStringAsFixed(1)} GB'),
      ('Disk Free (C:)', '${info.diskFreeGb} GB'),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items
          .map((e) => _InfoChip(label: e.$1, value: e.$2, cs: cs))
          .toList(),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.value, required this.cs});
  final String label;
  final String value;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                  letterSpacing: 0.4)),
          const SizedBox(height: 2),
          Text(value,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _VolumeControl extends StatelessWidget {
  const _VolumeControl({
    required this.volume,
    required this.controller,
    required this.os,
    required this.onChanged,
  });
  final int? volume;
  final TextEditingController controller;
  final OsControlService os;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final vol = volume ?? 50;
    return Row(
      children: [
        Icon(
          vol == 0
              ? Icons.volume_off_rounded
              : vol < 40
                  ? Icons.volume_down_rounded
                  : Icons.volume_up_rounded,
          color: cs.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Slider(
            value: vol.toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            label: '$vol%',
            onChanged: (v) {
              final level = v.round();
              controller.text = level.toString();
              onChanged(level);
              try {
                os.setVolume(level);
              } catch (_) {}
            },
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 52,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
              isDense: true,
              suffixText: '%',
            ),
            onSubmitted: (v) {
              final level = int.tryParse(v)?.clamp(0, 100);
              if (level != null) {
                os.setVolume(level);
                onChanged(level);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _QuickLaunchGrid extends StatelessWidget {
  const _QuickLaunchGrid({required this.os});
  final OsControlService os;

  static const _apps = [
    // System Utilities
    ('Notepad', 'notepad.exe', Icons.edit_note_rounded),
    ('Calculator', 'calc.exe', Icons.calculate_rounded),
    ('Explorer', 'explorer.exe', Icons.folder_open_rounded),
    ('Task Manager', 'taskmgr.exe', Icons.bar_chart_rounded),
    (
      'Terminal',
      'powershell.exe',
      Icons.terminal_rounded
    ), // Fixed: use PowerShell
    ('CMD', 'cmd.exe', Icons.code_rounded),
    ('Disk Manager', 'diskmgmt.msc', Icons.storage_rounded),
    ('Device Manager', 'devmgmt.msc', Icons.devices_rounded),
    ('Services', 'services.msc', Icons.settings_rounded),
    ('Event Viewer', 'eventvwr.exe', Icons.notifications_rounded),
    ('Resource Monitor', 'resmon.exe', Icons.memory_rounded),
    ('Performance Monitor', 'perfmon.exe', Icons.show_chart_rounded),

    // Windows Settings Pages (ms-settings: URIs)
    ('Settings', 'ms-settings:', Icons.settings_rounded),
    ('System Settings', 'ms-settings:system', Icons.computer_rounded),
    ('Display', 'ms-settings:display', Icons.brightness_4_rounded),
    ('Sound', 'ms-settings:sound', Icons.volume_up_rounded),
    ('Bluetooth', 'ms-settings:bluetooth', Icons.bluetooth_rounded),
    ('Network', 'ms-settings:network-status', Icons.router_rounded),
    ('Privacy', 'ms-settings:privacy', Icons.privacy_tip_rounded),
    ('Apps & Features', 'ms-settings:appsfeatures', Icons.apps_rounded),
    (
      'Update & Security',
      'ms-settings:update-security',
      Icons.security_rounded
    ),
    ('Ease of Access', 'ms-settings:easeofaccess', Icons.accessibility_rounded),

    // Development Tools
    ('Notepad++', 'notepad++.exe', Icons.code_rounded),
    ('VS Code', 'code.exe', Icons.terminal_rounded),
    ('Visual Studio', 'devenv.exe', Icons.build_rounded),

    // Common Apps
    ('Paint', 'mspaint.exe', Icons.palette_rounded),
    ('Wordpad', 'write.exe', Icons.description_rounded),
    ('Snipping Tool', 'SnippingTool.exe', Icons.screenshot_rounded),
    ('Sticky Notes', 'StikyNot.exe', Icons.note_rounded),
    ('Clock', 'ClockApp.exe', Icons.schedule_rounded),
    ('Alarm & Clock', 'ms-clock:', Icons.alarm_rounded),
    ('Weather', 'ms-weather:', Icons.cloud_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _apps.map((app) {
        return InkWell(
          onTap: () {
            _launchApp(context, app.$2, app.$1);
            _snack(context, 'Launching ${app.$1}…');
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 90,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(app.$3, size: 22, color: cs.primary),
                const SizedBox(height: 6),
                Text(
                  app.$1,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Launch an app, handling both executables and URI schemes
  Future<void> _launchApp(
    BuildContext context,
    String pathOrUri,
    String appName,
  ) async {
    final ok = await os.launchApp(pathOrUri);

    if (!context.mounted) return;

    if (ok) {
      _snack(context, 'Launching $appName...');
    } else {
      _snack(context, 'Failed to launch $appName');
    }
  }
}

// ── Apps Tab (Installed Applications) ──────────────────────────────────────────

class _AppsTab extends StatefulWidget {
  const _AppsTab({required this.os});
  final OsControlService os;

  @override
  State<_AppsTab> createState() => _AppsTabState();
}

class _AppsTabState extends State<_AppsTab> {
  List<_AppInfo> _apps = [];
  bool _loading = false;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    setState(() => _loading = true);
    try {
      // Query installed apps from Windows registry
      const cmd =
          r'''powershell.exe -NoProfile -Command "Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object { $_.DisplayName -ne $null } | Select-Object -Property @{Name='Name';Expression={$_.DisplayName}},@{Name='Path';Expression={$_.InstallLocation}} | ConvertTo-Json -Depth 1"''';
      final result = widget.os.runCommand(cmd);

      if (result.succeeded && result.stdout.isNotEmpty) {
        // Parse JSON and populate apps
        final apps = <_AppInfo>[];
        try {
          // Simple parsing of installed app names
          final lines = result.stdout
              .split('\n')
              .where((l) => l.contains('DisplayName'))
              .toList();
          for (final line in lines) {
            final name = line
                .replaceFirst('DisplayName', '')
                .replaceAll(RegExp(r'[":,]'), '')
                .trim();
            if (name.isNotEmpty) {
              apps.add(_AppInfo(name: name, path: ''));
            }
          }
          setState(() {
            _apps = apps;
            _loading = false;
          });
        } catch (e) {
          debugPrint('Error parsing apps: $e');
          _showSampleApps();
        }
      } else {
        _showSampleApps();
      }
    } catch (e) {
      debugPrint('Error loading apps: $e');
      _showSampleApps();
    }
  }

  void _showSampleApps() {
    // Fallback to common Windows applications
    setState(() {
      _apps = [
        _AppInfo(name: 'Google Chrome', path: 'chrome.exe'),
        _AppInfo(name: 'Mozilla Firefox', path: 'firefox.exe'),
        _AppInfo(name: 'Microsoft Edge', path: 'msedge.exe'),
        _AppInfo(name: '7-Zip', path: '7z.exe'),
        _AppInfo(name: 'VLC Media Player', path: 'vlc.exe'),
        _AppInfo(name: 'WinRAR', path: 'WinRAR.exe'),
        _AppInfo(name: 'Adobe Reader', path: 'AcroRd32.exe'),
        _AppInfo(name: 'Notepad', path: 'notepad.exe'),
        _AppInfo(name: 'LibreOffice Writer', path: 'swriter.exe'),
        _AppInfo(name: 'Blender', path: 'blender.exe'),
      ];
      _loading = false;
    });
  }

  List<_AppInfo> get _filtered {
    if (_filter.isEmpty) return _apps;
    return _apps
        .where((a) => a.name.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search apps…',
                  prefixIcon: Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                ),
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: _loadApps,
              child: const Icon(Icons.refresh_rounded, size: 16),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (_filtered.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.apps_rounded,
                      size: 40,
                      color: cs.onSurfaceVariant.withValues(alpha: 0.3)),
                  const SizedBox(height: 12),
                  Text('No apps found',
                      style: TextStyle(color: cs.onSurfaceVariant)),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: _filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final app = _filtered[i];
                return ListTile(
                  leading: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child:
                        Icon(Icons.apps_rounded, size: 16, color: cs.primary),
                  ),
                  title: Text(app.name,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: app.path.isNotEmpty
                      ? Text(app.path,
                          style: TextStyle(
                              fontSize: 11, color: cs.onSurfaceVariant))
                      : null,
                  trailing: _IconAction(
                    icon: Icons.open_in_new_rounded,
                    tooltip: 'Launch',
                    onTap: () => _launchApp(app.name, app.path),
                  ),
                  dense: true,
                );
              },
            ),
          ),
      ],
    );
  }

  void _launchApp(String appName, String path) {
    // Prefer using the actual install path/URI when launching installed apps
    var tgt = path;
    if (tgt.startsWith('\\') && tgt.endsWith('\\') && !tgt.contains(':')) {
      tgt = tgt.replaceAll(RegExp(r'^\\+|\\+\$'), '');
      debugPrint('AppsTab: stripped surrounding backslashes -> $tgt');
    }

    if (tgt.contains(':') && !tgt.contains('\\')) {
      final cmd = 'cmd.exe /C start "" "${tgt}"';
      final result = widget.os.runCommand(cmd);
      if (result.succeeded) {
        _snack(context, 'Launching $appName…');
        return;
      }
      _snack(context, 'Failed to launch $appName');
      return;
    }

    final cmd =
        'powershell.exe -NoProfile -Command "Start-Process \'${tgt}\' -WindowStyle Normal"';
    final result = widget.os.runCommand(cmd);
    if (result.succeeded) {
      _snack(context, 'Launching $appName…');
    } else {
      _snack(context, 'Failed to launch $appName');
    }
  }
}

class _AppInfo {
  final String name;
  final String path;
  _AppInfo({required this.name, required this.path});
}

// ── Shared helpers ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(
      {required this.label, required this.icon, required this.cs});
  final String label;
  final IconData icon;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: cs.onSurfaceVariant),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: cs.outlineVariant, height: 1)),
      ],
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IconButton(
      icon: Icon(icon, size: 16, color: color ?? cs.onSurfaceVariant),
      tooltip: tooltip,
      onPressed: onTap,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
    );
  }
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
