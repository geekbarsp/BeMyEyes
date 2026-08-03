import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class OcrService {
  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);
  Future<String> read(String path) async {
    final result =
        await _recognizer.processImage(InputImage.fromFilePath(path));
    return result.text.trim();
  }

  Future<void> dispose() => _recognizer.close();
}
