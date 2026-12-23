import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AppSettings {
  final bool aiProcessingMode;
  final double entitySensitivity;
  final String accentColor;

  AppSettings({
    this.aiProcessingMode = true,
    this.entitySensitivity = 75.0,
    this.accentColor = 'blue',
  });

  AppSettings copyWith({
    bool? aiProcessingMode,
    double? entitySensitivity,
    String? accentColor,
  }) {
    return AppSettings(
      aiProcessingMode: aiProcessingMode ?? this.aiProcessingMode,
      entitySensitivity: entitySensitivity ?? this.entitySensitivity,
      accentColor: accentColor ?? this.accentColor,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  static const _aiModeKey = 'ai_processing_mode';
  static const _sensitivityKey = 'entity_sensitivity';

  final Box _box;

  SettingsNotifier(this._box) : super(_load(_box));

  static AppSettings _load(Box box) {
    final defaults = AppSettings();
    return AppSettings(
      aiProcessingMode: box.get(_aiModeKey, defaultValue: defaults.aiProcessingMode) as bool,
      entitySensitivity: box.get(_sensitivityKey, defaultValue: defaults.entitySensitivity) as double,
    );
  }

  void toggleAiMode(bool value) {
    state = state.copyWith(aiProcessingMode: value);
    _box.put(_aiModeKey, value);
  }

  void setSensitivity(double value) {
    state = state.copyWith(entitySensitivity: value);
    _box.put(_sensitivityKey, value);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(Hive.box('settings'));
});
