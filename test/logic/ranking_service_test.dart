import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/domain/models/context_memory.dart';
import 'package:nothink/src/domain/models/decision.dart';
import 'package:nothink/src/domain/models/recall_result.dart';
import 'package:nothink/src/logic/ranking_service.dart';

import '../support/fakes.dart';

List<String> search(
  String query, {
  List<Decision> decisions = const [],
  List<ContextMemory> memories = const [],
}) =>
    [
      for (final r in RankingService().rank(query: query, decisions: decisions, memories: memories))
        switch (r) {
          ValDecision(:final decision) => decision.title,
          ValMemory(:final memory) => memory.entityName,
          ValSuggestion(:final suggestion) => suggestion,
        }
    ];

void main() {
  group('matching', () {
    final memories = [
      memory('Home wifi', 'abc123'),
      memory('Rohit', 'Birthday is 4 March'),
      memory('Gym', 'Locker 12', tags: ['health']),
    ];

    test('finds a memory from a natural question', () {
      expect(search("what's the wifi password", memories: memories), ['Home wifi']);
      expect(search('when is rohit birthday?', memories: memories), ['Rohit']);
    });

    test('treats Wi-Fi and wifi as the same word', () {
      expect(search('Wi-Fi', memories: memories), ['Home wifi']);
      expect(search('wifi', memories: [memory('Office Wi-Fi', 'x')]), ['Office Wi-Fi']);
    });

    test('matches partly typed words, plurals and tags', () {
      expect(search('roh', memories: memories), ['Rohit']);
      expect(search('movies', decisions: [decision('Which movie')]), ['Which movie']);
      expect(search('health', memories: memories), ['Gym']);
    });

    test("matches a decision's choice", () {
      expect(search('dal', decisions: [decision('Lunch', choice: 'Dal + Rice')]), ['Lunch']);
    });

    test('ignores filler words and unrelated items', () {
      expect(search('what is the zebra', memories: [memory('The car', 'is what we drive')]), isEmpty);
      expect(search('pin', memories: [memory('Shopping', 'milk')]), isEmpty);
    });

    test('still matches when only filler words are typed', () {
      expect(search('what', decisions: [decision('What to eat')]), ['What to eat']);
    });

    test('works in non-Latin scripts', () {
      expect(search('रोहित', memories: [memory('रोहित', 'x'), memory('घर', 'y')]), ['रोहित']);
    });
  });

  group('ordering', () {
    test('an item matching more words comes first, whatever its type or reuse', () {
      expect(
        search(
          'pick rohit birthday gift',
          decisions: [decision('Birthday', reuseCount: 100)],
          memories: [memory('Rohit birthday', 'Wants a gift card')],
        ),
        ['Rohit birthday', 'Birthday'],
      );
    });

    test('a locked decision comes before an equal match', () {
      expect(
        search('lunch', decisions: [decision('Lunch out', reuseCount: 50), decision('Lunch in', locked: true)]),
        ['Lunch in', 'Lunch out'],
      );
    });

    test('a more reused decision comes before an equal match', () {
      expect(
        search('lunch', decisions: [decision('Lunch A'), decision('Lunch B', reuseCount: 3)]),
        ['Lunch B', 'Lunch A'],
      );
    });

    test('the kind of question decides between equal matches', () {
      final decisions = [decision('Lunch rule')];
      final memories = [memory('Lunch place', 'x')];
      expect(search('what should I have for lunch', decisions: decisions, memories: memories).first, 'Lunch rule');
      expect(search('where is lunch', decisions: decisions, memories: memories).first, 'Lunch place');
    });
  });
}
