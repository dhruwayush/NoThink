import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum VoiceStart { listening, unavailable }

/// Turns speech into text with the phone's own speech service.
class VoiceInput {
  // Without this the plugin wants Bluetooth permission just to start.
  static final _options = [SpeechToText.androidNoBluetooth];

  final _speech = SpeechToText();
  void Function()? _onStopped;

  /// Starts listening, asking for the microphone the first time. [onText] gets
  /// everything heard so far. [onStopped] is called once, however it ends.
  Future<VoiceStart> start({required void Function(String text) onText, required void Function() onStopped}) async {
    try {
      final available = await _speech.initialize(
        options: _options,
        onError: (_) => _stopped(),
        onStatus: (status) {
          // "notListening" comes earlier, before the final words have arrived.
          if (status == SpeechToText.doneStatus) _stopped();
        },
      );
      if (!available) return VoiceStart.unavailable;
      _onStopped = onStopped;
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) => onText(result.recognizedWords),
        listenOptions: SpeechListenOptions(cancelOnError: true),
      );
      return VoiceStart.listening;
    } on Exception {
      // Thrown on phones that have no speech service.
      _onStopped = null;
      return VoiceStart.unavailable;
    }
  }

  Future<void> stop() async {
    final stopping = _onStopped;
    await _speech.stop();
    // The last words can take a moment. Don't rely on the service to finish.
    await Future<void>.delayed(const Duration(seconds: 3));
    if (stopping != null && identical(_onStopped, stopping)) _stopped();
  }

  void _stopped() {
    final callback = _onStopped;
    _onStopped = null;
    callback?.call();
  }
}
