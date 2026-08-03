import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart';

class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _initialized = false;
  Completer<void>? _sessionDone;

  Future<String?> listen({String? localeId}) async {
    if (!_initialized) {
      _initialized = await _speech.initialize(
        onStatus: (status) {
          if (status == SpeechToText.doneStatus ||
              status == SpeechToText.notListeningStatus) {
            if (_sessionDone?.isCompleted == false) _sessionDone!.complete();
          }
        },
        onError: (_) {
          if (_sessionDone?.isCompleted == false) _sessionDone!.complete();
        },
      );
    }
    if (!_initialized) return null;
    String heard = '';
    _sessionDone = Completer<void>();
    await _speech.listen(
      onResult: (result) => heard = result.recognizedWords,
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        cancelOnError: false,
      ),
    );
    await Future.any([
      _sessionDone!.future,
      Future<void>.delayed(const Duration(seconds: 9)),
    ]);
    if (_speech.isListening) await _speech.stop();
    return heard.trim().isEmpty ? null : heard.trim();
  }

  Future<void> stop() async {
    if (_speech.isListening) await _speech.stop();
    if (_sessionDone?.isCompleted == false) _sessionDone!.complete();
  }
}
