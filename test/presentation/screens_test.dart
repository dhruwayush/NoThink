import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:nothink/src/core/theme/app_theme.dart';
import 'package:nothink/src/presentation/providers/ai_suggestion_provider.dart';
import 'package:nothink/src/presentation/providers/repositories_provider.dart';
import 'package:nothink/src/presentation/providers/settings_provider.dart';
import 'package:nothink/src/presentation/screens/home_screen.dart';

import '../support/fakes.dart';

void main() {
  late FakeDecisionRepository decisions;
  late FakeMemoryRepository memories;

  setUp(() {
    decisions = FakeDecisionRepository([decision('Lunch', choice: 'Dal', category: 'Food', reuseCount: 2)]);
    memories = FakeMemoryRepository([memory('Gate', '1234')]);
  });

  Future<void> start(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final settings = (await tester.runAsync(() => Hive.openBox('settings', bytes: Uint8List(0))))!;
    addTearDown(() => tester.runAsync(settings.close));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        decisionRepositoryProvider.overrideWithValue(decisions),
        memoryRepositoryProvider.overrideWithValue(memories),
        settingsProvider.overrideWith((ref) => SettingsNotifier(settings)),
        aiServiceProvider.overrideWithValue(FakeAiService()),
      ],
      child: MaterialApp(theme: AppTheme.darkTheme, home: const HomeScreen()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tab(String label) => find.widgetWithText(NavigationDestination, label);

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  group('recall', () {
    testWidgets('shows recent answers without searching', (tester) async {
      await start(tester);
      expect(find.text('Dal'), findsOneWidget);
      expect(find.text('1234'), findsOneWidget);
    });

    testWidgets('searching shows only matches, and clearing goes back', (tester) async {
      await start(tester);
      await search(tester, 'gate code');
      expect(find.text('1234'), findsOneWidget);
      expect(find.text('Dal'), findsNothing);
      await tap(tester, find.byTooltip('Clear search'));
      expect(find.text('Dal'), findsOneWidget);
    });

    testWidgets('the AI suggestion follows the saved answers', (tester) async {
      await start(tester);
      await tap(tester, find.byTooltip('Settings'));
      await tap(tester, find.byType(Switch));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await search(tester, 'what should I have for lunch');
      await tester.pump(aiSuggestionDelay);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('AI: what should I have for lunch')).dy,
        greaterThan(tester.getTopLeft(find.text('Dal')).dy),
      );
    });

    testWidgets('a search with no match can be saved straight away', (tester) async {
      await start(tester);
      await search(tester, 'Parking spot');
      await tap(tester, find.text('Add memory'));
      expect(find.widgetWithText(TextFormField, 'Parking spot'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(1), 'B12');
      await tap(tester, find.text('Save memory'));
      expect(memories.items.values.last.entityName, 'Parking spot');
      expect(find.text('B12'), findsOneWidget);
    });

    testWidgets('explains itself when nothing is saved', (tester) async {
      decisions.items.clear();
      memories.items.clear();
      await start(tester);
      expect(find.text('Nothing saved yet'), findsOneWidget);
      expect(find.text('Add decision'), findsOneWidget);
    });
  });

  group('saved item', () {
    Future<void> delete(WidgetTester tester, String answer) async {
      await tap(tester, find.byTooltip('Delete'));
      await tap(tester, find.widgetWithText(TextButton, answer));
    }

    testWidgets('deleting a decision removes it', (tester) async {
      await start(tester);
      await tap(tester, find.text('Dal'));
      await delete(tester, 'Delete');
      expect(decisions.items, isEmpty);
      expect(find.text('Dal'), findsNothing);
      expect(find.text('1234'), findsOneWidget);
    });

    testWidgets('deleting a memory removes it', (tester) async {
      await start(tester);
      await tap(tester, find.text('1234'));
      await delete(tester, 'Delete');
      expect(memories.items, isEmpty);
      expect(find.text('1234'), findsNothing);
    });

    testWidgets('cancelling a delete keeps the item', (tester) async {
      await start(tester);
      await tap(tester, find.text('Dal'));
      await delete(tester, 'Cancel');
      expect(decisions.items, hasLength(1));
    });

    testWidgets('"Use this" is counted and shown in Insights', (tester) async {
      await start(tester);
      await tap(tester, find.text('Dal'));
      await tap(tester, find.text('Use this'));
      expect(decisions.items['Lunch']!.reuseCount, 3);
      await tap(tester, tab('Insights'));
      expect(find.text('You skipped deciding again 3 times.', findRichText: true), findsOneWidget);
      expect(find.text('Used 3×'), findsOneWidget);
    });

    testWidgets('editing saves the text and the lock', (tester) async {
      await start(tester);
      await tap(tester, find.text('Dal'));
      await tap(tester, find.byTooltip('Edit'));
      await tester.enterText(find.byType(TextFormField).at(1), 'Soup');
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Save'));
      expect(decisions.items['Lunch']!.finalChoice, 'Soup');
      expect(decisions.items['Lunch']!.isDefault, isTrue);
      expect(find.text('Soup'), findsOneWidget);
    });

    testWidgets('back while editing discards the edit but stays on the item', (tester) async {
      await start(tester);
      await tap(tester, find.text('Dal'));
      await tap(tester, find.byTooltip('Edit'));
      await tester.enterText(find.byType(TextFormField).at(1), 'Soup');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Dal'), findsOneWidget);
      expect(find.text('Use this'), findsOneWidget);
      expect(decisions.items['Lunch']!.finalChoice, 'Dal');
    });
  });

  group('adding', () {
    testWidgets('a decision is saved with its topic and lock', (tester) async {
      await start(tester);
      await tap(tester, find.text('Add decision'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Dinner');
      await tester.enterText(find.byType(TextFormField).at(1), 'Soup');
      await tap(tester, find.text('Work'));
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('Save decision'));
      final saved = decisions.items.values.last;
      expect((saved.title, saved.finalChoice, saved.category, saved.isDefault), ('Dinner', 'Soup', 'Work', true));
    });

    testWidgets('topic and lock are optional', (tester) async {
      await start(tester);
      await tap(tester, find.text('Add decision'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Dinner');
      await tester.enterText(find.byType(TextFormField).at(1), 'Soup');
      await tap(tester, find.text('Save decision'));
      final saved = decisions.items.values.last;
      expect((saved.category, saved.isDefault), (null, false));
    });

    testWidgets('a memory is saved with its tags', (tester) async {
      await start(tester);
      await tap(tester, find.text('Add memory'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Rohit');
      await tester.enterText(find.byType(TextFormField).at(1), 'Likes tea');
      await tap(tester, find.text('People'));
      await tap(tester, find.text('New tag'));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Office');
      await tap(tester, find.text('Add'));
      await tap(tester, find.text('Save memory'));
      expect(memories.items.values.last.tags, ['People', 'Office']);
    });

    testWidgets('empty fields are explained and nothing is saved', (tester) async {
      await start(tester);
      await tap(tester, find.text('Add decision'));
      await tap(tester, find.text('Save decision'));
      expect(find.text('Write what you need to decide'), findsOneWidget);
      expect(find.text('Write the answer'), findsOneWidget);
      expect(decisions.items, hasLength(1));
    });
  });

  testWidgets('the Saved tab filters by kind', (tester) async {
    await start(tester);
    await tap(tester, tab('Saved'));
    await tap(tester, find.text('Memories'));
    expect(find.text('1234'), findsOneWidget);
    expect(find.text('Dal'), findsNothing);
  });

  testWidgets('back returns to the first tab', (tester) async {
    await start(tester);
    await tap(tester, tab('Insights'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
  });

  testWidgets('settings copies all data as JSON', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await start(tester);
    await tap(tester, find.byTooltip('Settings'));
    await tap(tester, find.text('Copy all data'));
    expect(copied, allOf(contains('"Dal"'), contains('"1234"')));
  });

  // Overflowing layouts fail a widget test by themselves.
  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone with large text', const Size(320, 640), 2.0),
    ('phone with the keyboard open', const Size(390, 420), 1.0),
    ('tablet', const Size(1024, 768), 1.0),
  ]) {
    testWidgets('every screen fits: $name', (tester) async {
      decisions.items['long'] = decision('What to wear to work when it is raining and there is a client visit',
          choice: 'Navy blazer, grey trousers and the waterproof shoes by the door', reuseCount: 120, locked: true);
      await start(tester, size: size, textScale: scale);
      await tap(tester, tab('Saved'));
      await tap(tester, tab('Insights'));
      await tap(tester, tab('Recall'));
      await search(tester, 'zzz');
      await tap(tester, find.text('Add memory'));
      await tap(tester, find.byType(CloseButton));
      await tap(tester, find.text('Add decision'));
      await tap(tester, find.byType(CloseButton));
      await search(tester, 'raining');
      await tap(tester, find.textContaining('Navy blazer'));
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byTooltip('Cancel editing'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Settings'));
      await tester.scrollUntilVisible(find.text('Delete everything'), 100, scrollable: find.byType(Scrollable).last);
      await tap(tester, find.text('Delete everything'));
    });
  }

  testWidgets('text contrast and tap targets meet the guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    Future<void> check() async {
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }

    await check();
    await tap(tester, tab('Saved'));
    await check();
    await tap(tester, tab('Insights'));
    await check();
    await tap(tester, tab('Recall'));
    await tap(tester, find.text('Dal'));
    await check();
    semantics.dispose();
  });
}
