import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class RecordingEntry {
  final String name;
  final String path;
  final DateTime date;
  final int size;

  RecordingEntry({
    required this.name,
    required this.path,
    required this.date,
    required this.size,
  });

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String get formattedDate {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class RecordingsRepository {
  Future<Directory> get _recordingsDir async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDocDir.path, 'Maya', 'Recordings'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<List<RecordingEntry>> listRecordings() async {
    final dir = await _recordingsDir;
    final files = dir.listSync().whereType<File>().toList();
    
    final entries = files.map((file) {
      final stat = file.statSync();
      return RecordingEntry(
        name: p.basename(file.path),
        path: file.path,
        date: stat.modified,
        size: stat.size,
      );
    }).toList();

    // Sort by date descending
    entries.sort((a, b) => b.date.compareTo(a.date));
    return entries;
  }

  Future<void> deleteRecording(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
