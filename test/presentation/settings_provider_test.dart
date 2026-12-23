import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:nothink/src/presentation/providers/settings_provider.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('nothink_test');
    Hive.init(dir.path);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('settings survive a restart', () async {
    var box = await Hive.openBox('settings');
    final first = SettingsNotifier(box);
    expect(first.state.aiProcessingMode, isTrue);
    first.toggleAiMode(false);
    first.setSensitivity(30);
    await box.close();

    box = await Hive.openBox('settings');
    final second = SettingsNotifier(box);
    expect(second.state.aiProcessingMode, isFalse);
    expect(second.state.entitySensitivity, 30);
  });
}
