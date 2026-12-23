import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/presentation/providers/repositories_provider.dart';
import 'package:nothink/src/presentation/screens/add_decision_screen.dart';
import 'package:nothink/src/presentation/screens/history_screen.dart';
import 'package:nothink/src/presentation/screens/recall_detail_screen.dart';

import '../support/fakes.dart';

void main() {
  late FakeDecisionRepository decisions;
  late FakeMemoryRepository memories;

  setUp(() {
    decisions = FakeDecisionRepository([decision('Lunch', choice: 'Dal', reuseCount: 2)]);
    memories = FakeMemoryRepository([memory('Gate', '1234')]);
  });

  /// Opens [screen] on top of the history screen.
  Future<void> open(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        decisionRepositoryProvider.overrideWithValue(decisions),
        memoryRepositoryProvider.overrideWithValue(memories),
      ],
      child: const MaterialApp(home: HistoryScreen()),
    ));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }

  Future<void> delete(WidgetTester tester, String answer) async {
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.text(answer));
    await tester.pumpAndSettle();
  }

  testWidgets('deleting a decision removes it', (tester) async {
    await open(tester, RecallDetailScreen(item: decisions.items['Lunch']));
    await delete(tester, 'Delete');
    expect(decisions.items, isEmpty);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Lunch'), findsNothing);
    expect(find.text('Gate'), findsOneWidget);
  });

  testWidgets('deleting a memory removes it', (tester) async {
    await open(tester, RecallDetailScreen(item: memories.items['Gate']));
    await delete(tester, 'Delete');
    expect(memories.items, isEmpty);
    expect(find.text('Gate'), findsNothing);
  });

  testWidgets('cancelling a delete keeps the item', (tester) async {
    await open(tester, RecallDetailScreen(item: decisions.items['Lunch']));
    await delete(tester, 'Cancel');
    expect(decisions.items, hasLength(1));
  });

  testWidgets('"Use This" counts a reuse and history shows it', (tester) async {
    await open(tester, RecallDetailScreen(item: decisions.items['Lunch']));
    await tester.tap(find.text('Use This'));
    await tester.pumpAndSettle();
    expect(decisions.items['Lunch']!.reuseCount, 3);
    expect(find.text('3x'), findsOneWidget);
  });

  testWidgets('a decision can be locked when added', (tester) async {
    decisions.items.clear();
    await open(tester, const AddDecisionScreen());
    await tester.enterText(find.byType(TextField).at(0), 'Dinner');
    await tester.enterText(find.byType(TextField).at(1), 'Soup');
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.text('Confirm & Forget'));
    await tester.pumpAndSettle();
    expect(decisions.items.values.single.isDefault, isTrue);
  });

  testWidgets('a decision is not locked unless asked', (tester) async {
    decisions.items.clear();
    await open(tester, const AddDecisionScreen());
    await tester.enterText(find.byType(TextField).at(0), 'Dinner');
    await tester.enterText(find.byType(TextField).at(1), 'Soup');
    await tester.tap(find.text('Confirm & Forget'));
    await tester.pumpAndSettle();
    expect(decisions.items.values.single.isDefault, isFalse);
  });

  testWidgets('a decision can be locked later by editing it', (tester) async {
    await open(tester, RecallDetailScreen(item: decisions.items['Lunch']));
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check).first);
    await tester.pumpAndSettle();
    expect(decisions.items['Lunch']!.isDefault, isTrue);
  });
}
