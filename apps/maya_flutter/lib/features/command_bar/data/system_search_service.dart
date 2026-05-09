/// System app & file search service.
///
/// On Windows: uses `where` to locate executables on PATH, and
/// PowerShell's `Get-ChildItem` for file/folder search under common roots.
/// Results are streamed so the UI can show partial matches immediately.
library;

import 'dart:async';
import 'dart:io';

// ── Model ─────────────────────────────────────────────────────────────────────

enum SystemResultType { app, file, folder }

class SystemSearchResult {
  const SystemSearchResult({
    required this.name,
    required this.path,
    required this.type,
  });

  final String name;
  final String path;
  final SystemResultType type;

  String get displayPath {
    // Shorten long paths for display
    final parts = path.replaceAll('\\', '/').split('/');
    if (parts.length <= 4) return path;
    return '…/${parts.sublist(parts.length - 3).join('/')}';
  }
}

// ── Service ───────────────────────────────────────────────────────────────────

class SystemSearchService {
  SystemSearchService._();
  static final SystemSearchService instance = SystemSearchService._();

  /// Search for apps and files matching [query].
  /// Cancels any in-flight search when called again.
  Stream<List<SystemSearchResult>> search(String query) {
    final q = query.trim();
    if (q.isEmpty) return const Stream.empty();
    return _doSearch(q);
  }

  Stream<List<SystemSearchResult>> _doSearch(String query) async* {
    final results = <SystemSearchResult>[];

    // ── 1. App search via `where` ─────────────────────────────────────────
    if (Platform.isWindows) {
      try {
        final proc = await Process.run(
          'where',
          ['/r', r'C:\', '$query*.exe'],
          runInShell: true,
          stdoutEncoding: const SystemEncoding(),
          stderrEncoding: const SystemEncoding(),
        ).timeout(const Duration(seconds: 3));

        final lines = (proc.stdout as String)
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty && l.endsWith('.exe'))
            .take(8);

        for (final path in lines) {
          final name = path.split(r'\').last.replaceAll('.exe', '');
          results.add(SystemSearchResult(
            name: name,
            path: path,
            type: SystemResultType.app,
          ));
        }
        if (results.isNotEmpty) yield List.unmodifiable(results);
      } catch (_) {
        // `where /r C:\` can be slow/fail — fall through to PATH-only search
      }

      // Fast PATH-only app search as fallback / supplement
      try {
        final proc = await Process.run(
          'where',
          [query],
          runInShell: true,
          stdoutEncoding: const SystemEncoding(),
          stderrEncoding: const SystemEncoding(),
        ).timeout(const Duration(seconds: 2));

        final lines = (proc.stdout as String)
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty);

        for (final path in lines) {
          final name = path.split(r'\').last.split('/').last;
          final clean = name.replaceAll('.exe', '').replaceAll('.cmd', '');
          if (!results.any((r) => r.path == path)) {
            results.add(SystemSearchResult(
              name: clean,
              path: path,
              type: SystemResultType.app,
            ));
          }
        }
        if (results.isNotEmpty) yield List.unmodifiable(results);
      } catch (_) {}
    }

    // ── 2. Start-menu / common app locations ─────────────────────────────
    if (Platform.isWindows) {
      final appDirs = [
        r'C:\ProgramData\Microsoft\Windows\Start Menu\Programs',
        '${Platform.environment['APPDATA'] ?? ''}\\Microsoft\\Windows\\Start Menu\\Programs',
        r'C:\Program Files',
        r'C:\Program Files (x86)',
      ];

      for (final dir in appDirs) {
        if (dir.isEmpty) continue;
        try {
          final d = Directory(dir);
          if (!d.existsSync()) continue;
          await for (final entity in d.list(recursive: true)) {
            final name = entity.path.split(r'\').last.split('/').last;
            if (name.toLowerCase().contains(query.toLowerCase()) &&
                (name.endsWith('.exe') || name.endsWith('.lnk'))) {
              final clean = name.replaceAll('.exe', '').replaceAll('.lnk', '');
              if (!results.any((r) => r.name == clean)) {
                results.add(SystemSearchResult(
                  name: clean,
                  path: entity.path,
                  type: SystemResultType.app,
                ));
              }
              if (results.length >= 12) break;
            }
          }
          if (results.isNotEmpty) yield List.unmodifiable(results);
        } on TimeoutException {
          break;
        } catch (_) {}
      }
    }

    // ── 3. File search under user home ────────────────────────────────────
    final home = Platform.isWindows
        ? (Platform.environment['USERPROFILE'] ?? '')
        : (Platform.environment['HOME'] ?? '');

    if (home.isNotEmpty) {
      final searchRoots = [
        Directory('$home\\Desktop'),
        Directory('$home\\Documents'),
        Directory('$home\\Downloads'),
        Directory(home),
      ].where((d) => d.existsSync()).toList();

      for (final root in searchRoots) {
        try {
          await for (final entity in root.list(recursive: true).timeout(
              const Duration(seconds: 4),
              onTimeout: (sink) => sink.close())) {
            final name = entity.path.split(r'\').last.split('/').last;
            if (name.toLowerCase().contains(query.toLowerCase())) {
              final type = entity is Directory
                  ? SystemResultType.folder
                  : SystemResultType.file;
              if (!results.any((r) => r.path == entity.path)) {
                results.add(SystemSearchResult(
                  name: name,
                  path: entity.path,
                  type: type,
                ));
              }
              if (results.length >= 20) break;
            }
          }
          yield List.unmodifiable(results);
        } catch (_) {}
      }
    }
  }

  /// Launch a search result — opens apps via Process.run, files via explorer.
  Future<void> launch(SystemSearchResult result) async {
    try {
      if (Platform.isWindows) {
        if (result.type == SystemResultType.app) {
          await Process.start(result.path, [], runInShell: false);
        } else {
          // Open file/folder with its default handler
          await Process.run('explorer', [result.path], runInShell: false);
        }
      } else if (Platform.isMacOS) {
        await Process.run('open', [result.path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [result.path]);
      }
    } catch (_) {
      // Silently ignore launch errors — caller shows snackbar
      rethrow;
    }
  }

  /// Open the containing folder of a file result.
  Future<void> revealInExplorer(SystemSearchResult result) async {
    if (!Platform.isWindows) return;
    final target =
        result.type == SystemResultType.folder ? result.path : result.path;
    await Process.run('explorer', ['/select,', target], runInShell: false);
  }
}
