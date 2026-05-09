import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/note.dart';

enum NoteSortMode {
  updatedNewest,
  createdNewest,
  alphabetical,
}

class NoteLocalStore {
  Database? _db;

  Future<Database> _database() async {
    if (_db != null) {
      return _db!;
    }

    final supportDir = await getApplicationSupportDirectory();
    final dbPath = p.join(supportDir.path, 'maya_notes.db');

    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, _) async {
        await db.execute('''
CREATE TABLE notes(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  is_pinned INTEGER NOT NULL DEFAULT 0,
  is_favorite INTEGER NOT NULL DEFAULT 0,
  category TEXT NOT NULL DEFAULT 'General',
  tags_csv TEXT NOT NULL DEFAULT '',
  color INTEGER NOT NULL DEFAULT 4294967295,
  is_archived INTEGER NOT NULL DEFAULT 0,
  reminder_at TEXT,
  deleted_at TEXT
)
''');
        await db.execute(
            'CREATE INDEX idx_notes_updated ON notes(updated_at DESC)');
        await db
            .execute('CREATE INDEX idx_notes_pinned ON notes(is_pinned DESC)');
        await db
            .execute('CREATE INDEX idx_notes_archived ON notes(is_archived)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE notes ADD COLUMN deleted_at TEXT');
        }
      },
    );

    return _db!;
  }

  Future<List<Note>> list({
    String query = '',
    String category = 'All',
    bool pinnedOnly = false,
    bool favoritesOnly = false,
    bool includeArchived = false,
    bool includeTrashed = false,
    bool trashedOnly = false,
    NoteSortMode sortMode = NoteSortMode.updatedNewest,
  }) async {
    final db = await _database();
    final clauses = <String>[];
    final args = <Object?>[];
    final normalized = query.trim();

    if (trashedOnly) {
      clauses.add('deleted_at IS NOT NULL');
    } else if (!includeTrashed) {
      clauses.add('deleted_at IS NULL');
    }

    if (!includeArchived) {
      clauses.add('is_archived = 0');
    }

    if (normalized.isNotEmpty) {
      clauses.add('(title LIKE ? OR content LIKE ? OR tags_csv LIKE ?)');
      final term = '%$normalized%';
      args
        ..add(term)
        ..add(term)
        ..add(term);
    }

    if (category.trim().isNotEmpty && category != 'All') {
      clauses.add('category = ?');
      args.add(category);
    }

    if (pinnedOnly) {
      clauses.add('is_pinned = 1');
    }

    if (favoritesOnly) {
      clauses.add('is_favorite = 1');
    }

    final where = clauses.isEmpty ? null : clauses.join(' AND ');
    final orderBy = switch (sortMode) {
      NoteSortMode.updatedNewest => 'is_pinned DESC, datetime(updated_at) DESC',
      NoteSortMode.createdNewest => 'is_pinned DESC, datetime(created_at) DESC',
      NoteSortMode.alphabetical => 'is_pinned DESC, title COLLATE NOCASE ASC',
    };

    final rows = await db.query(
      'notes',
      where: where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );

    return rows.map(Note.fromMap).toList(growable: false);
  }

  Future<Note> create({
    required String title,
    required String content,
    String category = 'General',
    List<String> tags = const <String>[],
    int color = 0xFFFFFFFF,
  }) async {
    final db = await _database();
    final now = DateTime.now();
    final normalizedTitle = title.trim().isEmpty ? 'Untitled' : title.trim();

    final id = await db.insert('notes', {
      'title': normalizedTitle,
      'content': content,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'is_pinned': 0,
      'is_favorite': 0,
      'category': category,
      'tags_csv': tags.join(','),
      'color': color,
      'is_archived': 0,
      'reminder_at': null,
      'deleted_at': null,
    });

    return Note(
      id: id,
      title: normalizedTitle,
      content: content,
      createdAt: now,
      updatedAt: now,
      category: category,
      tags: tags,
      color: color,
    );
  }

  Future<void> update(Note note) async {
    final db = await _database();
    await db.update(
      'notes',
      {
        'title': note.title.trim().isEmpty ? 'Untitled' : note.title.trim(),
        'content': note.content,
        'created_at': note.createdAt.toIso8601String(),
        'updated_at': note.updatedAt.toIso8601String(),
        'is_pinned': note.isPinned ? 1 : 0,
        'is_favorite': note.isFavorite ? 1 : 0,
        'category': note.category,
        'tags_csv': note.tags.join(','),
        'color': note.color,
        'is_archived': note.isArchived ? 1 : 0,
        'reminder_at': note.reminderAt?.toIso8601String(),
        'deleted_at': note.deletedAt?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[note.id],
    );
  }

  Future<void> delete(int id) async {
    final db = await _database();
    await db.delete('notes', where: 'id = ?', whereArgs: <Object?>[id]);
  }

  Future<void> moveToTrash(int id) async {
    final db = await _database();
    await db.update(
      'notes',
      <String, Object?>{
        'deleted_at': DateTime.now().toIso8601String(),
        'is_archived': 0,
      },
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> restoreFromTrash(int id) async {
    final db = await _database();
    await db.update(
      'notes',
      <String, Object?>{'deleted_at': null},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
  }

  Future<void> purgeTrash() async {
    final db = await _database();
    await db.delete('notes', where: 'deleted_at IS NOT NULL');
  }

  Future<void> insertImported(Note note) async {
    final db = await _database();
    await db.insert('notes', <String, Object?>{
      'title': note.title.trim().isEmpty ? 'Untitled' : note.title.trim(),
      'content': note.content,
      'created_at': note.createdAt.toIso8601String(),
      'updated_at': note.updatedAt.toIso8601String(),
      'is_pinned': note.isPinned ? 1 : 0,
      'is_favorite': note.isFavorite ? 1 : 0,
      'category': note.category,
      'tags_csv': note.tags.join(','),
      'color': note.color,
      'is_archived': note.isArchived ? 1 : 0,
      'reminder_at': note.reminderAt?.toIso8601String(),
      'deleted_at': note.deletedAt?.toIso8601String(),
    });
  }

  Future<NoteStats> stats() async {
    final db = await _database();

    final total = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM notes WHERE is_archived = 0'),
        ) ??
        0;
    final pinned = Sqflite.firstIntValue(
          await db.rawQuery(
              'SELECT COUNT(*) FROM notes WHERE is_pinned = 1 AND is_archived = 0'),
        ) ??
        0;
    final favorites = Sqflite.firstIntValue(
          await db.rawQuery(
              'SELECT COUNT(*) FROM notes WHERE is_favorite = 1 AND is_archived = 0'),
        ) ??
        0;
    final archived = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM notes WHERE is_archived = 1'),
        ) ??
        0;
    final trashed = Sqflite.firstIntValue(
          await db.rawQuery(
              'SELECT COUNT(*) FROM notes WHERE deleted_at IS NOT NULL'),
        ) ??
        0;

    final since = DateTime.now().subtract(const Duration(days: 1));
    final recent = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM notes WHERE datetime(updated_at) >= datetime(?)',
            <Object?>[since.toIso8601String()],
          ),
        ) ??
        0;

    return NoteStats(
      total: total,
      pinned: pinned,
      favorites: favorites,
      archived: archived,
      trashed: trashed,
      recent: recent,
    );
  }
}
