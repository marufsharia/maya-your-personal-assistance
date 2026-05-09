import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/clipboard_entry.dart';

enum ClipboardSortMode {
  newest,
  oldest,
  mostUsed,
}

class ClipboardStats {
  const ClipboardStats({
    required this.total,
    required this.pinned,
    required this.favorites,
    required this.sensitive,
    required this.last24Hours,
  });

  final int total;
  final int pinned;
  final int favorites;
  final int sensitive;
  final int last24Hours;
}

class ClipboardLocalStore {
  ClipboardLocalStore({this.maxHistory = 200});

  final int maxHistory;
  Database? _db;

  Future<Database> _database() async {
    if (_db != null) {
      return _db!;
    }

    final appSupportDir = await getApplicationSupportDirectory();
    final dbPath = p.join(appSupportDir.path, 'maya_clipboard.db');

    _db = await openDatabase(
      dbPath,
      version: 4,
      onCreate: (db, _) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
              "ALTER TABLE clipboard_items ADD COLUMN source TEXT NOT NULL DEFAULT 'manual'");
          await db.execute(
              'ALTER TABLE clipboard_items ADD COLUMN copy_count INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE clipboard_items ADD COLUMN last_copied_at TEXT');
        }
        if (oldVersion < 3) {
          await db.execute(
              'ALTER TABLE clipboard_items ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              "ALTER TABLE clipboard_items ADD COLUMN category TEXT NOT NULL DEFAULT 'General'");
          await db.execute(
              "ALTER TABLE clipboard_items ADD COLUMN tags_csv TEXT NOT NULL DEFAULT ''");
          await db.execute(
              'ALTER TABLE clipboard_items ADD COLUMN is_sensitive INTEGER NOT NULL DEFAULT 0');
        }
        if (oldVersion < 4) {
          await db.execute(
              'ALTER TABLE clipboard_items ADD COLUMN image_path TEXT');
        }
      },
    );

    return _db!;
  }

  Future<List<ClipboardEntry>> list({
    String query = '',
    bool pinnedOnly = false,
    bool favoritesOnly = false,
    bool recentOnly = false,
    String? category,
    ClipboardSortMode sortMode = ClipboardSortMode.newest,
  }) async {
    final db = await _database();
    final normalized = query.trim();
    final clauses = <String>[];
    final args = <Object?>[];

    if (normalized.isNotEmpty) {
      clauses.add('content LIKE ?');
      args.add('%$normalized%');
    }
    if (pinnedOnly) {
      clauses.add('is_pinned = 1');
    }
    if (favoritesOnly) {
      clauses.add('is_favorite = 1');
    }
    if (category != null && category.trim().isNotEmpty && category != 'All') {
      clauses.add('category = ?');
      args.add(category);
    }
    if (recentOnly) {
      final since = DateTime.now().subtract(const Duration(hours: 24));
      clauses.add('datetime(created_at) >= datetime(?)');
      args.add(since.toIso8601String());
    }

    if (normalized.isNotEmpty) {
      final lower = normalized.toLowerCase();
      if (lower.contains('last copied code')) {
        clauses.add('type = ?');
        args.add('code');
      } else if (lower.contains('last copied link')) {
        clauses.add('type = ?');
        args.add('link');
      } else if (lower.contains('last copied email')) {
        clauses.add('type = ?');
        args.add('email');
      } else if (lower.contains('last copied favorite')) {
        clauses.add('is_favorite = 1');
      }
    }

    final whereClause = clauses.isEmpty ? null : clauses.join(' AND ');
    final orderBy = switch (sortMode) {
      ClipboardSortMode.newest => 'is_pinned DESC, datetime(created_at) DESC',
      ClipboardSortMode.oldest => 'is_pinned DESC, datetime(created_at) ASC',
      ClipboardSortMode.mostUsed =>
        'is_pinned DESC, copy_count DESC, datetime(created_at) DESC',
    };

    final rows = await db.query(
      'clipboard_items',
      where: whereClause,
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );

    return rows.map(ClipboardEntry.fromMap).toList(growable: false);
  }

  Future<ClipboardEntry> insertText(String text,
      {required String source, String? forcedCategory}) async {
    final db = await _database();
    final normalized = text.trim();
    final now = DateTime.now();
    final type = _detectType(normalized);
    final sensitive = _isSensitiveText(normalized);
    final inferredCategory = forcedCategory ?? _inferCategory(type);

    final existing = await db.query(
      'clipboard_items',
      where: 'content = ?',
      whereArgs: [normalized],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final entry = ClipboardEntry.fromMap(existing.first);
      await db.update(
        'clipboard_items',
        {
          'created_at': now.toIso8601String(),
          'source': source,
          'type': type,
          'category': inferredCategory,
          'is_sensitive': sensitive ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      final updated = entry.copyWith(
        createdAt: now,
        source: source,
        type: type,
        category: inferredCategory,
        isSensitive: sensitive,
      );
      await _trimHistory(db);
      return updated;
    }

    final id = await db.insert('clipboard_items', {
      'content': normalized,
      'type': type,
      'source': source,
      'is_pinned': 0,
      'is_favorite': 0,
      'category': inferredCategory,
      'tags_csv': '',
      'is_sensitive': sensitive ? 1 : 0,
      'copy_count': 0,
      'last_copied_at': null,
      'image_path': null,
      'created_at': now.toIso8601String(),
    });

    await _trimHistory(db);

    return ClipboardEntry(
      id: id,
      content: normalized,
      type: type,
      source: source,
      isPinned: false,
      isFavorite: false,
      category: inferredCategory,
      tags: const [],
      isSensitive: sensitive,
      copyCount: 0,
      lastCopiedAt: null,
      createdAt: now,
    );
  }

  Future<void> updatePin({required int id, required bool isPinned}) async {
    final db = await _database();
    await db.update(
      'clipboard_items',
      {'is_pinned': isPinned ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteById(int id) async {
    final db = await _database();
    await db.delete('clipboard_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteMany(List<int> ids) async {
    if (ids.isEmpty) {
      return;
    }
    final db = await _database();
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(
      'clipboard_items',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<void> updatePinMany(List<int> ids, {required bool isPinned}) async {
    if (ids.isEmpty) {
      return;
    }
    final db = await _database();
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.update(
      'clipboard_items',
      {'is_pinned': isPinned ? 1 : 0},
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<void> updateFavorite(
      {required int id, required bool isFavorite}) async {
    final db = await _database();
    await db.update(
      'clipboard_items',
      {'is_favorite': isFavorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateFavoriteMany(List<int> ids,
      {required bool isFavorite}) async {
    if (ids.isEmpty) {
      return;
    }
    final db = await _database();
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.update(
      'clipboard_items',
      {'is_favorite': isFavorite ? 1 : 0},
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<void> incrementCopyCount(int id) async {
    final db = await _database();
    await db.rawUpdate(
      'UPDATE clipboard_items SET copy_count = copy_count + 1, last_copied_at = ? WHERE id = ?',
      [DateTime.now().toIso8601String(), id],
    );
  }

  Future<void> updateContent({
    required int id,
    required String content,
    String source = 'edited',
    String? category,
    List<String>? tags,
  }) async {
    final db = await _database();
    final normalized = content.trim();
    final type = _detectType(normalized);
    final sensitive = _isSensitiveText(normalized);
    final nextCategory = category ?? _inferCategory(type);
    final values = <String, Object?>{
      'content': normalized,
      'type': type,
      'source': source,
      'category': nextCategory,
      'is_sensitive': sensitive ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    };
    if (tags != null) {
      values['tags_csv'] = tags.join(',');
    }

    await db.update(
      'clipboard_items',
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<ClipboardEntry> insertImage(String filePath,
      {required String source}) async {
    final db = await _database();
    final normalized = filePath.trim();
    final now = DateTime.now();
    const type = 'image';
    final inferredCategory = _inferCategory(type);

    final existing = await db.query(
      'clipboard_items',
      where: 'image_path = ?',
      whereArgs: [normalized],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final entry = ClipboardEntry.fromMap(existing.first);
      await db.update(
        'clipboard_items',
        {
          'created_at': now.toIso8601String(),
          'source': source,
          'type': type,
          'category': inferredCategory,
          'image_path': normalized,
        },
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      final updated = entry.copyWith(
        createdAt: now,
        source: source,
        type: type,
        category: inferredCategory,
        imagePath: normalized,
      );
      await _trimHistory(db);
      return updated;
    }

    final id = await db.insert('clipboard_items', {
      'content': p.basename(normalized),
      'type': type,
      'source': source,
      'is_pinned': 0,
      'is_favorite': 0,
      'category': inferredCategory,
      'tags_csv': '',
      'is_sensitive': 0,
      'copy_count': 0,
      'last_copied_at': null,
      'image_path': normalized,
      'created_at': now.toIso8601String(),
    });

    await _trimHistory(db);

    return ClipboardEntry(
      id: id,
      content: p.basename(normalized),
      type: type,
      source: source,
      isPinned: false,
      isFavorite: false,
      category: inferredCategory,
      tags: const [],
      isSensitive: false,
      copyCount: 0,
      lastCopiedAt: null,
      imagePath: normalized,
      createdAt: now,
    );
  }

  Future<void> updateMetadata({
    required int id,
    required String category,
    required List<String> tags,
  }) async {
    final db = await _database();
    await db.update(
      'clipboard_items',
      {
        'category': category,
        'tags_csv': tags.join(','),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<ClipboardStats> stats() async {
    final db = await _database();
    final totalRow =
        (await db.rawQuery('SELECT COUNT(*) AS count FROM clipboard_items'))
            .first;
    final pinnedRow = (await db.rawQuery(
            'SELECT COUNT(*) AS count FROM clipboard_items WHERE is_pinned = 1'))
        .first;
    final favoritesRow = (await db.rawQuery(
            'SELECT COUNT(*) AS count FROM clipboard_items WHERE is_favorite = 1'))
        .first;
    final sensitiveRow = (await db.rawQuery(
            'SELECT COUNT(*) AS count FROM clipboard_items WHERE is_sensitive = 1'))
        .first;
    final since = DateTime.now().subtract(const Duration(hours: 24));
    final recentRow = (await db.rawQuery(
      'SELECT COUNT(*) AS count FROM clipboard_items WHERE datetime(created_at) >= datetime(?)',
      [since.toIso8601String()],
    ))
        .first;

    return ClipboardStats(
      total: (totalRow['count'] as int?) ?? 0,
      pinned: (pinnedRow['count'] as int?) ?? 0,
      favorites: (favoritesRow['count'] as int?) ?? 0,
      sensitive: (sensitiveRow['count'] as int?) ?? 0,
      last24Hours: (recentRow['count'] as int?) ?? 0,
    );
  }

  Future<void> clearUnpinned() async {
    final db = await _database();
    await db.delete('clipboard_items', where: 'is_pinned = 0');
  }

  Future<void> clearOlderThanDays(int days) async {
    final db = await _database();
    final threshold = DateTime.now().subtract(Duration(days: days));
    await db.delete(
      'clipboard_items',
      where:
          'is_pinned = 0 AND is_favorite = 0 AND datetime(created_at) < datetime(?)',
      whereArgs: [threshold.toIso8601String()],
    );
  }

  Future<void> _trimHistory(Database db) async {
    final rows = await db.query(
      'clipboard_items',
      columns: ['id'],
      where: 'is_pinned = 0 AND is_favorite = 0',
      orderBy: 'datetime(created_at) DESC',
    );

    if (rows.length <= maxHistory) {
      return;
    }

    final idsToRemove = rows.skip(maxHistory).map((r) => r['id']).toList();
    final placeholders = List.filled(idsToRemove.length, '?').join(',');

    await db.delete(
      'clipboard_items',
      where: 'id IN ($placeholders)',
      whereArgs: idsToRemove,
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE clipboard_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        type TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'manual',
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'General',
        tags_csv TEXT NOT NULL DEFAULT '',
        is_sensitive INTEGER NOT NULL DEFAULT 0,
        copy_count INTEGER NOT NULL DEFAULT 0,
        last_copied_at TEXT,
        image_path TEXT,
        created_at TEXT NOT NULL
      )
    ''');
  }

  String _detectType(String value) {
    final text = value.trim();
    final imagePattern =
        RegExp(r'\.(png|jpe?g|bmp|gif|webp)', caseSensitive: false);
    final urlPattern = RegExp(r'^(https?:\/\/|www\.)', caseSensitive: false);
    final emailPattern = RegExp(r'^[\w\-.]+@[\w\-.]+\.[A-Za-z]{2,}$');
    final codePattern = RegExp(
      r'(class\s+\w+|function\s+\w+|=>|import\s+|const\s+|let\s+|var\s+|SELECT\s+\*|<\/?\w+>)',
      caseSensitive: false,
    );

    if (imagePattern.hasMatch(text) && File(text).existsSync()) {
      return 'image';
    }
    if (emailPattern.hasMatch(text)) {
      return 'email';
    }
    if (urlPattern.hasMatch(text)) {
      return 'link';
    }
    if (codePattern.hasMatch(text)) {
      return 'code';
    }
    return 'text';
  }

  String _inferCategory(String type) {
    switch (type) {
      case 'code':
        return 'Code';
      case 'email':
      case 'link':
        return 'Work';
      default:
        return 'Personal';
    }
  }

  bool _isSensitiveText(String text) {
    final patterns = <RegExp>[
      RegExp(r'\b\d{4}\s?\d{4}\s?\d{4}\s?\d{4}\b'),
      RegExp(r'\b\d{6}\b'),
      RegExp(r'(password|otp|cvv|secret|token)', caseSensitive: false),
    ];
    return patterns.any((pattern) => pattern.hasMatch(text));
  }
}
