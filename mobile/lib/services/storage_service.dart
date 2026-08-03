import 'package:hive_flutter/hive_flutter.dart';
import '../models/app_settings.dart';
import '../models/history_record.dart';

class StorageService {
  static const settingsBox = 'settings';
  static const historyBox = 'history';

  Future<void> init() async {
    await Hive.initFlutter();
    await Hive.openBox(settingsBox);
    await Hive.openBox(historyBox);
  }

  AppSettings loadSettings() {
    final raw = Hive.box(settingsBox).get('app');
    return raw is Map ? AppSettings.fromMap(raw) : const AppSettings();
  }

  Future<void> saveSettings(AppSettings value) =>
      Hive.box(settingsBox).put('app', value.toMap());
  List<HistoryRecord> history() => Hive.box(historyBox)
      .values
      .whereType<Map>()
      .map(HistoryRecord.fromMap)
      .toList()
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  Future<void> addHistory(HistoryRecord value) =>
      Hive.box(historyBox).put(value.id, value.toMap());
  Future<void> deleteHistory(String id) => Hive.box(historyBox).delete(id);
  Future<void> clearHistory() => Hive.box(historyBox).clear();
}
