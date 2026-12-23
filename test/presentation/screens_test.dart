import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:nothink/src/app.dart';
import 'package:nothink/src/data/services/device_auth.dart';
import 'package:nothink/src/logic/backup.dart';
import 'package:nothink/src/logic/choices.dart';
import 'package:nothink/src/data/services/android_bridge.dart';
import 'package:nothink/src/presentation/providers/ai_suggestion_provider.dart';
import 'package:nothink/src/presentation/providers/device_providers.dart';
import 'package:nothink/src/presentation/providers/lock_provider.dart';
import 'package:nothink/src/presentation/providers/repositories_provider.dart';
import 'package:nothink/src/presentation/providers/settings_provider.dart';

import '../support/fakes.dart';

void main() {
  late FakeDecisionRepository decisions;
  late FakeMemoryRepository memories;
  late FakeAndroidBridge android;
  late FakeReminderService reminders;
  late FakeVoiceInput voice;
  late FakeDeviceAuth auth;
  late FakeBackupFiles files;
  late DateTime now;

  setUp(() {
    android = FakeAndroidBridge();
    reminders = FakeReminderService();
    voice = FakeVoiceInput();
    auth = FakeDeviceAuth();
    files = FakeBackupFiles();
    now = DateTime(2025, 6, 10, 8); // Morning, so "Lunch" isn't due yet
    decisions = FakeDecisionRepository([decision('Lunch', choice: 'Dal', category: 'Food', reuseCount: 2)]);
    memories = FakeMemoryRepository([memory('Gate', '1234')]);
  });

  Future<void> start(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1, bool locked = false}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final settings = (await tester.runAsync(() => Hive.openBox('settings', bytes: Uint8List(0))))!;
    addTearDown(() => tester.runAsync(settings.close));
    if (locked) await tester.runAsync(() => settings.put('app_lock', true));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        decisionRepositoryProvider.overrideWithValue(decisions),
        memoryRepositoryProvider.overrideWithValue(memories),
        settingsProvider.overrideWith((ref) => SettingsNotifier(settings)),
        aiServiceProvider.overrideWithValue(FakeAiService()),
        androidBridgeProvider.overrideWithValue(android),
        reminderServiceProvider.overrideWithValue(reminders),
        voiceInputProvider.overrideWithValue(voice),
        deviceAuthProvider.overrideWithValue(auth),
        backupFilesProvider.overrideWithValue(files),
        clockProvider.overrideWithValue(() => now),
      ],
      child: const NoThinkApp(),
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
      await tap(tester, find.text('AI suggestions'));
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
      await tap(tester, find.text('Save changes'));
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

  group('quick add', () {
    testWidgets('"lunch = …" with enter saves a decision', (tester) async {
      decisions.items.clear();
      await start(tester);
      await search(tester, 'dinner = soup or salad');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final saved = decisions.items.values.single;
      expect((saved.title, saved.finalChoice, saved.otherChoices.single), ('Dinner', 'soup', 'salad'));
      expect(find.text('soup'), findsOneWidget); // Back on the list, search cleared
    });

    testWidgets('a repeated decision gets another answer instead of a copy', (tester) async {
      await start(tester);
      await search(tester, 'lunch = Roti');
      await tap(tester, find.text('Add as another answer'));
      expect(decisions.items, hasLength(1));
      expect(decisions.items['Lunch']!.otherChoices, ['Roti']);
      expect(decisions.items['Lunch']!.finalChoice, 'Dal');
    });

    testWidgets('a memory is only replaced by the button, never by enter', (tester) async {
      await start(tester);
      await search(tester, 'gate = 9999');
      expect(find.text('This replaces: 1234'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(memories.items['Gate']!.memory, '1234');
      await tap(tester, find.text('Replace'));
      expect(memories.items['Gate']!.memory, '9999');
      expect(memories.items, hasLength(1));
    });

    testWidgets('the guessed kind can be changed', (tester) async {
      await start(tester);
      await search(tester, 'Rohit = tea');
      await tap(tester, find.text('Memory'));
      await tap(tester, find.text('Save'));
      expect(memories.items.values.last.entityName, 'Rohit');
      expect(decisions.items, hasLength(1));
    });

    testWidgets('a birthday gets a yearly reminder', (tester) async {
      await start(tester);
      await search(tester, "Rohit's birthday is 4 March");
      expect(find.text('The day before 4 March, every year'), findsOneWidget);
      await tap(tester, find.text('Save'));
      final saved = memories.items.values.last;
      expect((saved.remindOn, saved.remindYearly, saved.remindDaysBefore), (DateTime(2026, 3, 4), true, 1));
      expect(reminders.permissionRequests, 1);
      expect(reminders.synced, contains(saved));
    });

    testWidgets('says so when notifications are blocked', (tester) async {
      reminders.allowed = false;
      await start(tester);
      await search(tester, "Rohit's birthday is 4 March");
      await tap(tester, find.text('Save'));
      expect(memories.items, hasLength(2));
      expect(find.textContaining("you won't be reminded"), findsOneWidget);
    });
  });

  group('voice', () {
    testWidgets('a spoken question is searched', (tester) async {
      await start(tester);
      await tester.tap(find.byTooltip('Speak'));
      await tester.pump();
      expect(find.text('Listening…'), findsOneWidget);
      voice.hear('what is the gate code');
      voice.finish();
      await tester.pumpAndSettle();
      expect(find.text('1234'), findsOneWidget);
      expect(find.text('Dal'), findsNothing);
      expect(find.text('Save'), findsNothing);
    });

    testWidgets('a spoken fact is saved after one tap', (tester) async {
      await start(tester);
      await tester.tap(find.byTooltip('Speak'));
      await tester.pump();
      voice.hear('locker code is 4821');
      voice.finish();
      await tester.pumpAndSettle();
      expect(memories.items, hasLength(1));
      await tap(tester, find.text('Save'));
      expect(memories.items.values.last.memory, '4821');
    });

    testWidgets('typing takes over from the microphone', (tester) async {
      await start(tester);
      await tester.tap(find.byTooltip('Speak'));
      await tester.pump();
      voice.hear('lun');
      await tester.pump();
      await search(tester, 'gate');
      voice.hear('lunch');
      await tester.pumpAndSettle();
      expect(find.text('1234'), findsOneWidget);
    });

    testWidgets('explains silence and a missing microphone', (tester) async {
      await start(tester);
      await tester.tap(find.byTooltip('Speak'));
      await tester.pump();
      voice.finish();
      await tester.pumpAndSettle();
      expect(find.textContaining("Didn't catch that"), findsOneWidget);
      voice.available = false;
      await tester.tap(find.byTooltip('Speak'));
      await tester.pumpAndSettle();
      expect(find.textContaining("Voice isn't available"), findsOneWidget);
      expect(find.byTooltip('Speak'), findsOneWidget);
    });
  });

  group('opened from outside', () {
    testWidgets('shared text becomes a memory', (tester) async {
      android.waiting = const LaunchAction(LaunchActionType.share, value: 'https://a.in/x?y=1', title: 'Recipe');
      await start(tester);
      expect(find.widgetWithText(TextFormField, 'Recipe'), findsOneWidget);
      await tap(tester, find.text('Save memory'));
      expect(memories.items.values.last.memory, 'https://a.in/x?y=1');
    });

    testWidgets('shared text also arrives while the app is open', (tester) async {
      await start(tester);
      android.send(const LaunchAction(LaunchActionType.share, value: 'Locker code is 77'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Locker code'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '77'), findsOneWidget);
    });

    testWidgets('the widget opens a decision, the search and the microphone', (tester) async {
      await start(tester);
      android.send(const LaunchAction(LaunchActionType.open, value: 'Lunch'));
      await tester.pumpAndSettle();
      expect(find.text('Use this'), findsOneWidget);
      android.send(const LaunchAction(LaunchActionType.search));
      await tester.pumpAndSettle();
      expect(find.text('Use this'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
      android.send(const LaunchAction(LaunchActionType.voice));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Stop listening'), findsOneWidget);
    });

    testWidgets('a reminder opens its memory, or says it was deleted', (tester) async {
      await start(tester);
      reminders.onOpened!('Gate');
      await tester.pumpAndSettle();
      expect(find.text('Use this'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      reminders.onOpened!('gone');
      await tester.pumpAndSettle();
      expect(find.text('That item has been deleted'), findsOneWidget);
    });

    testWidgets('the widget is told about changes but never about memories', (tester) async {
      await start(tester);
      expect(android.widgetJson, contains('Dal'));
      expect(android.widgetJson, isNot(contains('1234')));
      await tap(tester, find.text('Dal'));
      await tap(tester, find.byTooltip('Delete'));
      await tap(tester, find.text('Delete'));
      expect(android.widgetJson, isNot(contains('Dal')));
    });
  });

  group('the right answer', () {
    testWidgets('comes first at its time of day, until it is used', (tester) async {
      await start(tester);
      expect(find.text('Right now'), findsNothing);
      now = DateTime(2025, 6, 10, 12);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Right now'), findsOneWidget);
      await tap(tester, find.text('Dal'));
      await tap(tester, find.text('Use this'));
      expect(find.text('Right now'), findsNothing);
      expect(find.text('Dal'), findsOneWidget);
    });

    testWidgets('takes turns and asks whether the last one worked', (tester) async {
      decisions.items['Lunch'] = decision('Lunch', choice: 'Dal', others: ['Roti', 'Rice']);
      await start(tester);
      await tap(tester, find.text('Dal'));
      expect(find.text('Up next'), findsOneWidget);
      await tap(tester, find.text('Use this'));
      expect(find.text('Did “Dal” work?'), findsOneWidget);
      expect(find.text('Roti'), findsOneWidget);
      expect(find.text('3 answers · Used 1×'), findsOneWidget);
      await tap(tester, find.byTooltip('It worked'));
      expect(decisions.items['Lunch']!.successScore, 0.25);
      expect(find.text('Did “Dal” work?'), findsNothing);
    });

    testWidgets('can be swapped without using it', (tester) async {
      decisions.items['Lunch'] = decision('Lunch', choice: 'Dal', others: ['Roti']);
      await start(tester);
      await tap(tester, find.text('Dal'));
      await tap(tester, find.text('Something else'));
      expect(decisions.items['Lunch']!.finalChoice, 'Roti');
      expect(decisions.items['Lunch']!.reuseCount, 0);
    });

    testWidgets('the form handles several answers and the time of day', (tester) async {
      await start(tester);
      await tap(tester, find.text('Add decision'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Dinner');
      await tester.enterText(find.byType(TextFormField).at(1), 'Soup');
      for (final extra in ['Salad', 'Mistake', '']) {
        await tap(tester, find.text('Add another answer'));
        await tester.enterText(find.byType(TextFormField).last, extra);
      }
      await tap(tester, find.byTooltip('Remove answer 3'));
      await tap(tester, find.text('Surprise me'));
      expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Evening')).selected, isTrue);
      await tap(tester, find.text('Evening'));
      await tap(tester, find.text('Save decision'));
      final saved = decisions.items.values.last;
      expect(saved.finalChoice, 'Soup');
      expect(saved.otherChoices, ['Salad']);
      expect((saved.pickRandomly, saved.timeOfDay), (true, 'any'));
    });

    testWidgets('editing a memory can change its tags and add a reminder', (tester) async {
      memories.items['Passport'] = memory('Passport', 'Expires 12 June 2027', tags: ['Home']);
      await start(tester);
      await tap(tester, find.text('Expires 12 June 2027'));
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('A week before'));
      await tap(tester, find.text('Home'));
      await tap(tester, find.text('Work'));
      await tap(tester, find.text('Save changes'));
      final saved = memories.items['Passport']!;
      expect((saved.remindOn, saved.remindYearly, saved.remindDaysBefore), (DateTime(2027, 6, 12), false, 7));
      expect(saved.tags, ['Work']);
      expect(find.text('Reminder: A week before 12 June 2027'), findsOneWidget);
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

  group('backup', () {
    Future<void> open(WidgetTester tester, String label) async {
      await tap(tester, find.byTooltip('Settings'));
      await tester.scrollUntilVisible(find.text(label), 100, scrollable: find.byType(Scrollable).last);
      await tap(tester, find.text(label));
    }

    testWidgets('a backup restores everything on an empty phone', (tester) async {
      memories.items['Gate'] = memory('Gate', '1234', tags: ['Home'], remindOn: DateTime(2026, 3, 4));
      await start(tester);
      await open(tester, 'Back up');
      expect(find.textContaining('Anyone who opens the file can read it'), findsOneWidget);
      await tap(tester, find.text('Choose where'));
      expect(files.name, 'nothink-backup-2025-06-10.json');
      expect(find.text('Last backed up 10 Jun 2025'), findsOneWidget);

      // The message covers the last setting for a moment.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      final before = (Map.of(decisions.items), Map.of(memories.items));
      await tester.scrollUntilVisible(find.text('Delete everything'), 100, scrollable: find.byType(Scrollable).last);
      await tap(tester, find.text('Delete everything'));
      await tap(tester, find.widgetWithText(TextButton, 'Delete everything'));
      expect(decisions.items, isEmpty);

      await tap(tester, find.text('Restore'));
      expect(find.textContaining('Adds 1 decision and 1 memory from 10 Jun 2025'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Restore'));
      expect(decisions.items, before.$1);
      expect(memories.items, before.$2);
      expect(reminders.permissionRequests, 1);
      expect(reminders.synced, hasLength(1));
    });

    testWidgets('restoring never changes what is already there', (tester) async {
      files.file = utf8.encode(Backup(
        decisions: [decision('Lunch', choice: 'Old answer'), decision('Dinner')],
        memories: const [],
      ).encode());
      await start(tester);
      await open(tester, 'Restore');
      await tap(tester, find.widgetWithText(TextButton, 'Restore'));
      expect(decisions.items['Lunch']!.finalChoice, 'Dal');
      expect(decisions.items, contains('Dinner'));
      expect(find.text('Restored 1 item'), findsOneWidget);
      await tap(tester, find.text('Restore'));
      expect(find.textContaining('Nothing to restore'), findsOneWidget);
    });

    testWidgets('a wrong file or a cancelled picker changes nothing', (tester) async {
      files.file = utf8.encode('holiday photos');
      await start(tester);
      await open(tester, 'Restore');
      expect(find.textContaining("isn't a NoThink backup"), findsOneWidget);
      files.cancel = true;
      await tap(tester, find.text('Restore'));
      await tap(tester, find.text('Back up'));
      await tap(tester, find.text('Choose where'));
      expect(find.text('Not backed up yet'), findsOneWidget);
      expect((decisions.items.length, memories.items.length), (1, 1));
    });
  });

  group('lock', () {
    Future<void> leaveFor(WidgetTester tester, Duration absence) async {
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = now.add(absence);
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    final lockScreen = find.text('NoThink is locked');

    testWidgets('can only be turned on and off by the owner', (tester) async {
      await start(tester);
      await tap(tester, find.byTooltip('Settings'));
      bool isOn() => tester.widget<Switch>(find.byType(Switch).first).value;

      auth.result = AuthResult.notSetUp;
      await tap(tester, find.text('Lock NoThink'));
      expect(find.textContaining('Set up a fingerprint or PIN'), findsOneWidget);
      expect(isOn(), isFalse);

      auth.result = AuthResult.confirmed;
      await tap(tester, find.text('Lock NoThink'));
      expect((isOn(), android.isPrivate), (true, true));

      auth.result = AuthResult.failed;
      await tap(tester, find.text('Lock NoThink'));
      expect(isOn(), isTrue);

      auth.result = AuthResult.confirmed;
      await tap(tester, find.text('Lock NoThink'));
      expect((isOn(), android.isPrivate), (false, false));
    });

    testWidgets('shows nothing until unlocked', (tester) async {
      auth.result = AuthResult.failed;
      await start(tester, locked: true);
      expect(lockScreen, findsOneWidget);
      expect(find.text('Dal'), findsNothing);
      expect(auth.asked, 1); // Asked by itself, once

      await tap(tester, find.text('Unlock'));
      expect(lockScreen, findsOneWidget);
      auth.result = AuthResult.confirmed;
      await tap(tester, find.text('Unlock'));
      expect(lockScreen, findsNothing);
      expect(find.text('Dal'), findsOneWidget);
    });

    testWidgets('comes back after time away, but not after a quick switch', (tester) async {
      await start(tester, locked: true);
      expect(lockScreen, findsNothing);
      auth.result = AuthResult.failed;
      await leaveFor(tester, const Duration(seconds: 20));
      expect(lockScreen, findsNothing);
      await leaveFor(tester, const Duration(seconds: 40));
      expect(lockScreen, findsOneWidget);
    });

    testWidgets('turning the clock back does not get around it', (tester) async {
      await start(tester, locked: true);
      auth.result = AuthResult.failed;
      await leaveFor(tester, const Duration(hours: -2));
      expect(lockScreen, findsOneWidget);
    });

    testWidgets('a slow PIN entry still unlocks', (tester) async {
      auth.prompt = Completer();
      await start(tester, locked: true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 2));
      auth.prompt!.complete();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(lockScreen, findsNothing);
      expect(auth.asked, 1);
    });

    testWidgets('keeps half-written text, and back does not touch it', (tester) async {
      await start(tester, locked: true);
      await tap(tester, find.text('Add memory'));
      await tester.enterText(find.byType(TextFormField).at(0), 'Half written');
      auth.result = AuthResult.failed;
      await leaveFor(tester, const Duration(minutes: 5));
      expect(find.text('Half written'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      auth.result = AuthResult.confirmed;
      await tap(tester, find.text('Unlock'));
      expect(find.text('Half written'), findsOneWidget);
    });

    testWidgets('the microphone waits until unlocked', (tester) async {
      auth.result = AuthResult.failed;
      android.waiting = const LaunchAction(LaunchActionType.voice);
      await start(tester, locked: true);
      expect(android.waiting, isNotNull);
      auth.result = AuthResult.confirmed;
      await tap(tester, find.text('Unlock'));
      expect(find.byTooltip('Stop listening'), findsOneWidget);
    });

    testWidgets('gives way if the phone no longer has a screen lock', (tester) async {
      auth.result = AuthResult.notSetUp;
      await start(tester, locked: true);
      expect(lockScreen, findsNothing);
      expect(android.isPrivate, isFalse);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      auth.result = AuthResult.failed;
      await start(tester, locked: true, size: const Size(320, 420), textScale: 2);
      expect(find.text('Unlock'), findsOneWidget);
    });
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
          choice: 'Navy blazer, grey trousers and the waterproof shoes by the door',
          others: ['The other blazer'],
          reuseCount: 120,
          locked: true);
      decisions.items['used'] = decision('Breakfast', choice: 'Toast', lastUsedAt: now).used(now);
      await start(tester, size: size, textScale: scale);
      await tap(tester, tab('Saved'));
      await tap(tester, tab('Insights'));
      await tap(tester, tab('Recall'));
      await search(tester, 'zzz');
      await tap(tester, find.text('Add memory'));
      await tap(tester, find.byType(Switch));
      await tap(tester, find.text('OK'));
      await tap(tester, find.byType(CloseButton));
      await tap(tester, find.text('Add decision'));
      await tap(tester, find.text('Add another answer'));
      await tap(tester, find.byType(CloseButton));
      await search(tester, "Rohit's wedding anniversary is 4 March");
      await tap(tester, find.text('Save'));
      await search(tester, 'raining');
      await tap(tester, find.textContaining('Navy blazer'));
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byType(CloseButton));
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
