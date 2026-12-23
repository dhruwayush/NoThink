import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AppSettings {
  /// Off unless the user turns it on, because it sends saved items to the AI.
  final bool aiProcessingMode;

  /// Ask for a fingerprint, face or PIN before showing anything.
  final bool appLock;

  final DateTime? lastBackup;

  const AppSettings({this.aiProcessingMode = false, this.appLock = false, this.lastBackup});

  AppSettings copyWith({bool? aiProcessingMode, bool? appLock, DateTime? lastBackup}) => AppSettings(
        aiProcessingMode: aiProcessingMode ?? this.aiProcessingMode,
        appLock: appLock ?? this.appLock,
        lastBackup: lastBackup ?? this.lastBackup,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  static const _aiModeKey = 'ai_processing_mode';
  static const _appLockKey = 'app_lock';
  static const _lastBackupKey = 'last_backup';

  final Box _box;

  SettingsNotifier(this._box)
      : super(AppSettings(
          aiProcessingMode: _box.get(_aiModeKey, defaultValue: false) as bool,
          appLock: _box.get(_appLockKey, defaultValue: false) as bool,
          lastBackup: _box.get(_lastBackupKey) as DateTime?,
        ));

  void toggleAiMode(bool value) {
    state = state.copyWith(aiProcessingMode: value);
    _box.put(_aiModeKey, value);
  }

  void setAppLock(bool value) {
    state = state.copyWith(appLock: value);
    _box.put(_appLockKey, value);
  }

  void setLastBackup(DateTime time) {
    state = state.copyWith(lastBackup: time);
    _box.put(_lastBackupKey, time);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(Hive.box('settings'));
});
