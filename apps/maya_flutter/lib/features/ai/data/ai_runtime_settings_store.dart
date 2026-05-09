import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/ai_runtime_settings.dart';

class AiRuntimeSettingsStore {
  static const _fileName = 'maya_ai_runtime_settings.json';

  Future<AiRuntimeSettings> load() async {
    final file = await _settingsFile();
    if (!file.existsSync()) {
      return AiRuntimeSettings.defaults();
    }

    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AiRuntimeSettings.fromMap(decoded);
    } catch (_) {
      return AiRuntimeSettings.defaults();
    }
  }

  Future<void> save(AiRuntimeSettings settings) async {
    final file = await _settingsFile();
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(settings.toMap()), flush: true);
  }

  Future<File> _settingsFile() async {
    final supportDir = await getApplicationSupportDirectory();
    final path = p.join(supportDir.path, _fileName);
    return File(path);
  }
}
