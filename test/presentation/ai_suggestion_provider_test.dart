import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:nothink/src/presentation/providers/ai_suggestion_provider.dart';
import 'package:nothink/src/presentation/providers/query_provider.dart';
import 'package:nothink/src/presentation/providers/repositories_provider.dart';
import 'package:nothink/src/presentation/providers/settings_provider.dart';

import '../support/fakes.dart';

void main() {
  late ProviderContainer container;
  late Box settingsBox;

  // testWidgets gives these tests a fake clock, so the typing delay is instant.
  Future<void> start(WidgetTester tester, FakeAiService ai) async {
    settingsBox = (await tester.runAsync(() => Hive.openBox('settings', bytes: Uint8List(0))))!;
    addTearDown(() => tester.runAsync(settingsBox.close));
    container = ProviderContainer(overrides: [
      aiServiceProvider.overrideWithValue(ai),
      settingsProvider.overrideWith((ref) => SettingsNotifier(settingsBox)),
      decisionRepositoryProvider.overrideWithValue(FakeDecisionRepository([
        for (var i = 0; i < 12; i++) decision('Rule $i', lastUsedAt: DateTime(2025, 1, i + 1)),
      ])),
      memoryRepositoryProvider.overrideWithValue(FakeMemoryRepository([memory('Gate', '1234')])),
    ]);
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).toggleAiMode(true);
    container.listen(aiSuggestionProvider, (_, __) {});
  }

  void type(String text) {
    container.read(queryProvider.notifier).setQuery(text);
    container.read(aiSuggestionProvider);
  }

  testWidgets('waits for a pause in typing, then asks once', (tester) async {
    final ai = FakeAiService();
    await start(tester, ai);

    for (final text in ['what should', 'what should I', 'what should I eat']) {
      type(text);
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(ai.callCount, 0);

    await tester.pump(aiSuggestionDelay);
    await tester.pump();
    expect(ai.recommended, ['what should I eat']);
    expect(container.read(aiSuggestionProvider).value, 'AI: what should I eat');
  });

  testWidgets('sends the 10 most recently used decisions', (tester) async {
    final ai = FakeAiService();
    await start(tester, ai);
    type('what should I eat');
    await tester.pump(aiSuggestionDelay);
    await tester.pump();
    expect(ai.lastHistory.map((d) => d['title']), [for (var i = 11; i >= 2; i--) 'Rule $i']);
  });

  testWidgets('sends nothing when AI is switched off', (tester) async {
    final ai = FakeAiService(intent: 'DECISION');
    await start(tester, ai);
    container.read(settingsProvider.notifier).toggleAiMode(false);
    for (final text in ['what should I eat', 'dinner ideas tonight']) {
      type(text);
      await tester.pump(aiSuggestionDelay * 2);
    }
    expect(ai.callCount, 0);
  });

  testWidgets('switching AI off cancels a pending request', (tester) async {
    final ai = FakeAiService();
    await start(tester, ai);
    type('what should I eat');
    await tester.pump(const Duration(milliseconds: 200));
    container.read(settingsProvider.notifier).toggleAiMode(false);
    container.read(aiSuggestionProvider);
    await tester.pump(aiSuggestionDelay * 2);
    expect(ai.callCount, 0);
  });

  testWidgets('never sends something that is being saved', (tester) async {
    final ai = FakeAiService(intent: 'DECISION');
    await start(tester, ai);
    for (final text in ['salary = a lot', 'my salary is a lot', 'which bank = the blue one']) {
      type(text);
      await tester.pump(aiSuggestionDelay * 2);
    }
    expect(ai.callCount, 0);
  });

  testWidgets('never sends lookups or single words', (tester) async {
    final ai = FakeAiService(intent: 'DECISION');
    await start(tester, ai);
    for (final text in ['wifi password', 'where are my keys', 'dinner', '']) {
      type(text);
      await tester.pump(aiSuggestionDelay * 2);
    }
    expect(ai.callCount, 0);
  });

  testWidgets('sends saved items for an unclear search only if it is a decision', (tester) async {
    final ai = FakeAiService(intent: 'RECALL');
    await start(tester, ai);
    type('dinner ideas');
    await tester.pump(aiSuggestionDelay);
    await tester.pump();
    expect(ai.classified, ['dinner ideas']);
    expect(ai.recommended, isEmpty);
  });
}
