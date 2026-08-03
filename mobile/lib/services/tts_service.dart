import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  final FlutterTts _tts = FlutterTts();
  String lastSpoken = '';

  Future<void> configure(double rate, double pitch, String language) async {
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    await _tts.setLanguage(language);
    await _tts.awaitSpeakCompletion(true);
  }

  Future<void> speak(String text) async {
    lastSpoken = text;
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> repeat() async {
    if (lastSpoken.isNotEmpty) await speak(lastSpoken);
  }

  Future<void> stop() => _tts.stop();
  Future<void> pause() => _tts.pause();
  Future<void> resume() async {
    if (lastSpoken.isNotEmpty) await _tts.speak(lastSpoken);
  }
}
