import 'dart:convert';

import '../domain/note.dart';
import 'note_local_store.dart';

class NoteRepository {
  NoteRepository({NoteLocalStore? localStore})
      : _localStore = localStore ?? NoteLocalStore();

  final NoteLocalStore _localStore;

  Future<List<Note>> list({
    String query = '',
    String category = 'All',
    bool pinnedOnly = false,
    bool favoritesOnly = false,
    bool includeArchived = false,
    bool includeTrashed = false,
    bool trashedOnly = false,
    NoteSortMode sortMode = NoteSortMode.updatedNewest,
  }) {
    return _localStore.list(
      query: query,
      category: category,
      pinnedOnly: pinnedOnly,
      favoritesOnly: favoritesOnly,
      includeArchived: includeArchived,
      includeTrashed: includeTrashed,
      trashedOnly: trashedOnly,
      sortMode: sortMode,
    );
  }

  Future<Note> create({
    required String title,
    required String content,
    String category = 'General',
    List<String> tags = const <String>[],
    int color = 0xFFFFFFFF,
  }) {
    return _localStore.create(
      title: title,
      content: content,
      category: category,
      tags: tags,
      color: color,
    );
  }

  Future<void> save(Note note) => _localStore.update(note);

  Future<void> delete(Note note) => _localStore.delete(note.id);

  Future<void> moveToTrash(Note note) => _localStore.moveToTrash(note.id);

  Future<void> restoreFromTrash(Note note) =>
      _localStore.restoreFromTrash(note.id);

  Future<void> purgeTrash() => _localStore.purgeTrash();

  Future<NoteStats> stats() => _localStore.stats();

  String exportJson(List<Note> notes) {
    final payload = <String, Object?>{
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'notes': notes.map((note) => note.toMap()).toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  String exportMarkdown(List<Note> notes) {
    final chunks = <String>[];
    for (final note in notes) {
      chunks.add('''# ${note.title}

Category: ${note.category}
Tags: ${note.tags.join(', ')}
Pinned: ${note.isPinned}
Favorite: ${note.isFavorite}
Archived: ${note.isArchived}
Created: ${note.createdAt.toIso8601String()}
Updated: ${note.updatedAt.toIso8601String()}

${note.content}
''');
    }
    return chunks.join('\n---\n\n');
  }

  Future<int> importJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    final rows = switch (decoded) {
      {'notes': final List<dynamic> list} => list,
      List<dynamic> list => list,
      _ => <dynamic>[],
    };

    var imported = 0;
    for (final row in rows) {
      if (row is! Map) {
        continue;
      }
      final entry = row.map((key, value) => MapEntry('$key', value));
      final title = (entry['title'] as String?)?.trim() ?? '';
      final content = (entry['content'] as String?) ?? '';
      if (title.isEmpty && content.trim().isEmpty) {
        continue;
      }

      final tags = switch (entry['tags']) {
        List<dynamic> list =>
          list.map((item) => '$item').toList(growable: false),
        _ => ((entry['tags_csv'] as String?) ?? '')
            .split(',')
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList(growable: false),
      };

      final createdAt =
          DateTime.tryParse((entry['created_at'] as String?) ?? '') ??
              DateTime.now();
      final updatedAt =
          DateTime.tryParse((entry['updated_at'] as String?) ?? '') ??
              createdAt;

      await _localStore.insertImported(
        Note(
          id: 0,
          title: title.isEmpty ? 'Untitled' : title,
          content: content,
          createdAt: createdAt,
          updatedAt: updatedAt,
          isPinned: (entry['is_pinned'] == 1) || (entry['isPinned'] == true),
          isFavorite:
              (entry['is_favorite'] == 1) || (entry['isFavorite'] == true),
          category: (entry['category'] as String?) ?? 'General',
          tags: tags,
          color: (entry['color'] as int?) ?? 0xFFFFFFFF,
          isArchived:
              (entry['is_archived'] == 1) || (entry['isArchived'] == true),
          reminderAt:
              DateTime.tryParse((entry['reminder_at'] as String?) ?? ''),
          deletedAt: DateTime.tryParse((entry['deleted_at'] as String?) ?? ''),
        ),
      );
      imported += 1;
    }

    return imported;
  }

  Future<int> importMarkdown(String markdown) async {
    final blocks = markdown
        .split(RegExp(r'\n---\s*\n'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList(growable: false);

    var imported = 0;
    for (final block in blocks) {
      final lines = block.split('\n');
      final titleLine = lines.where((line) => line.startsWith('# ')).toList();
      final title = titleLine.isEmpty
          ? 'Imported Note'
          : titleLine.first.substring(2).trim();
      final content = lines
          .where((line) =>
              !line.startsWith('# ') &&
              !line.startsWith('Category: ') &&
              !line.startsWith('Tags: ') &&
              !line.startsWith('Pinned: ') &&
              !line.startsWith('Favorite: ') &&
              !line.startsWith('Archived: ') &&
              !line.startsWith('Created: ') &&
              !line.startsWith('Updated: '))
          .join('\n')
          .trim();

      await _localStore.insertImported(
        Note(
          id: 0,
          title: title.isEmpty ? 'Imported Note' : title,
          content: content,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );
      imported += 1;
    }

    return imported;
  }
}
