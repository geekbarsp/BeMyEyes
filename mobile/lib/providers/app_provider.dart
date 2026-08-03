import 'package:flutter/foundation.dart';
import '../models/app_settings.dart';
import '../models/history_record.dart';
import '../services/storage_service.dart';
import '../services/tts_service.dart';

class AppProvider extends ChangeNotifier {
  final StorageService storage;
  final TtsService tts;
  AppSettings settings = const AppSettings();
  List<HistoryRecord> history = [];
  bool busy = false;
  String? error;

  AppProvider(this.storage, this.tts);

  Future<void> initialize() async {
    settings = storage.loadSettings();
    history = storage.history();
    await tts.configure(settings.speechRate, settings.pitch, settings.language);
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings value) async {
    settings = value;
    await storage.saveSettings(value);
    await tts.configure(value.speechRate, value.pitch, value.language);
    notifyListeners();
  }

  void setBusy(bool value) {
    busy = value;
    error = null;
    notifyListeners();
  }

  void setError(String value) {
    busy = false;
    error = value;
    notifyListeners();
  }

  Future<void> speak(String text) => tts.speak(text);

  Future<void> record(
      {required String mode,
      String? question,
      required String response,
      double? confidence}) async {
    if (!settings.saveHistory) return;
    final item = HistoryRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        timestamp: DateTime.now(),
        mode: mode,
        question: question,
        response: response,
        confidence: confidence);
    await storage.addHistory(item);
    history = storage.history();
    notifyListeners();
  }

  Future<void> deleteRecord(String id) async {
    await storage.deleteHistory(id);
    history = storage.history();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await storage.clearHistory();
    history = [];
    notifyListeners();
  }
}
