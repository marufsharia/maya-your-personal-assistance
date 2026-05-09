import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:path/path.dart' as p;

class AudioRecordingService {
  AudioRecordingService() : _record = AudioRecorder();

  final AudioRecorder _record;

  Future<bool> hasPermission() => _record.hasPermission();

  Future<void> startRecording(String fileName) async {
    if (await _record.hasPermission()) {
      final appDocDir = await getApplicationDocumentsDirectory();
      final mayaDir = Directory(p.join(appDocDir.path, 'Maya', 'Recordings'));
      if (!await mayaDir.exists()) {
        await mayaDir.create(recursive: true);
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final path = p.join(mayaDir.path, '${fileName}_$timestamp.m4a');
      
      const config = RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      );
      
      await _record.start(config, path: path);
    }
  }

  Future<String?> stopRecording() async {
    return _record.stop();
  }

  Future<bool> isRecording() => _record.isRecording();
  
  Stream<Amplitude> onAmplitudeChanged() => 
      _record.onAmplitudeChanged(const Duration(milliseconds: 100));

  void dispose() {
    _record.dispose();
  }
}
