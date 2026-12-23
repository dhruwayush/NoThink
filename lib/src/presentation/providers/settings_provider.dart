import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AppSettings {
  /// Off unless the user turns it on, because it sends saved items to the AI.
  final bool aiProcessingMode;

  AppSettings({this.aiProcessingMode = false});
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  static const _aiModeKey = 'ai_processing_mode';

  final Box _box;

  SettingsNotifier(this._box)
      : super(AppSettings(aiProcessingMode: _box.get(_aiModeKey, defaultValue: false) as bool));

  void toggleAiMode(bool value) {
    state = AppSettings(aiProcessingMode: value);
    _box.put(_aiModeKey, value);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(Hive.box('settings'));
});
