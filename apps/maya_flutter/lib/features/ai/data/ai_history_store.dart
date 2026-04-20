import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/ai_history_entry.dart';

class AiHistoryStore {
  AiHistoryStore({this.maxEntries = 100});

  final int maxEntries;
  Database? _db;

  Future<Database> _database() async {
    if (_db != null) {
      return _db!;
    }

    final supportDir = await getApplicationSupportDirectory();
    final dbPath = p.join(supportDir.path, 'maya_ai_history.db');

    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE ai_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            operation TEXT NOT NULL,
            input_text TEXT NOT NULL,
            output_text TEXT NOT NULL,
            provider TEXT NOT NULL,
            created_at TEXT NOT NULL,
            tone TEXT NOT NULL,
            source_language TEXT NOT NULL,
            target_language TEXT NOT NULL
          )
        ''');
      },
    );

    return _db!;
  }

  Future<List<AiHistoryEntry>> listRecent() async {
    final db = await _database();
    final rows = await db.query(
      'ai_history',
      orderBy: 'datetime(created_at) DESC',
      limit: maxEntries,
    );
    return rows.map(AiHistoryEntry.fromMap).toList(growable: false);
  }

  Future<AiHistoryEntry> save({
    required String operation,
    required String inputText,
    required String outputText,
    required String provider,
    required String tone,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final db = await _database();
    final now = DateTime.now();
    final id = await db.insert('ai_history', {
      'operation': operation,
      'input_text': inputText,
      'output_text': outputText,
      'provider': provider,
      'created_at': now.toIso8601String(),
      'tone': tone,
      'source_language': sourceLanguage,
      'target_language': targetLanguage,
    });

    await _trim(db);

    return AiHistoryEntry(
      id: id,
      operation: operation,
      inputText: inputText,
      outputText: outputText,
      provider: provider,
      createdAt: now,
      tone: tone,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
    );
  }

  Future<void> clear() async {
    final db = await _database();
    await db.delete('ai_history');
  }

  Future<void> _trim(Database db) async {
    final rows = await db.query(
      'ai_history',
      columns: ['id'],
      orderBy: 'datetime(created_at) DESC',
    );
    if (rows.length <= maxEntries) {
      return;
    }

    final ids = rows.skip(maxEntries).map((row) => row['id']).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(
      'ai_history',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }
}
