import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';

class VoiceRecognitionService {
  VoiceRecognitionService() : _speech = SpeechToText();

  final SpeechToText _speech;

  bool get isAvailable => _speech.isAvailable;
  bool get isListening => _speech.isListening;

  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(SpeechRecognitionError error) onError,
  }) {
    return _speech.initialize(
      onStatus: onStatus,
      onError: onError,
    );
  }

  Future<void> startListening({
    required void Function(SpeechRecognitionResult result) onResult,
    required void Function(double level) onSoundLevelChange,
    String? localeId,
  }) {
    return _speech.listen(
      onResult: onResult,
      onSoundLevelChange: onSoundLevelChange,
      localeId: localeId,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  Future<void> stop() => _speech.stop();

  Future<void> cancel() => _speech.cancel();
}
