import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/domain/models/decision.dart';
import 'package:nothink/src/logic/choices.dart';
import 'package:nothink/src/logic/day_part.dart';
import 'package:nothink/src/logic/for_now.dart';
import 'package:nothink/src/logic/ranking_service.dart';

import '../support/fakes.dart';

void main() {
  final noon = DateTime(2025, 6, 10, 12);
  List<String> titles(Iterable<Decision> decisions) => [for (final d in decisions) d.title];

  test('items saved by older versions still load', () {
    final json = decision('Lunch').toJson()
      ..removeWhere((key, _) => {'other_choices', 'pick_randomly', 'awaiting_feedback_for'}.contains(key));
    expect(Decision.fromJson(json).choices, ['x']);
  });

  group('several answers', () {
    test('take turns and come round again', () {
      var d = decision('Lunch', choice: 'a', others: ['b', 'c']);
      final used = <String>[];
      for (var i = 0; i < 4; i++) {
        used.add(d.finalChoice);
        d = d.used(noon);
      }
      expect(used, ['a', 'b', 'c', 'a']);
      expect(d.reuseCount, 4);
    });

    test('picked at random never repeat straight away or get lost', () {
      var d = decision('Lunch', choice: 'a', others: ['b', 'c']).copyWith(pickRandomly: true);
      final random = Random(1);
      for (var i = 0; i < 50; i++) {
        final next = d.withNextChoice(random);
        expect(next.finalChoice, isNot(d.finalChoice));
        expect(next.choices.toSet(), {'a', 'b', 'c'});
        d = next;
      }
    });
  });

  test('feedback moves a decision up or down within limits', () {
    var good = decision('Lunch at home'), bad = decision('Lunch at work');
    for (var i = 0; i < 9; i++) {
      good = good.rated(worked: true);
      bad = bad.rated(worked: false);
    }
    expect((good.successScore, bad.successScore), (1.0, -1.0));
    final results = RankingService().rank(query: 'lunch', decisions: [bad, good], memories: []);
    expect(results.first.toString(), contains('at home'));
    expect(results, hasLength(2)); // Still found, only lower
  });

  test('the day is split at 5, 11, 16 and 22', () {
    DayPart at(int hour) => DayPart.at(DateTime(2025, 6, 10, hour));
    expect([at(4), at(5), at(11), at(16), at(22)],
        [DayPart.night, DayPart.morning, DayPart.midday, DayPart.evening, DayPart.night]);
    expect(DayPart.startOf(DateTime(2025, 6, 10, 2)), DateTime(2025, 6, 9, 22));
    expect(DayPart.nextStart(DateTime(2025, 6, 10, 23)), DateTime(2025, 6, 11, 5));
    expect(DayPart.nextStart(DateTime(2025, 6, 10, 2)), DateTime(2025, 6, 10, 5));
  });

  test('a decision goes by its chosen time, then by its title', () {
    expect(decision('Work lunch').dayPart, DayPart.midday);
    expect(decision('Work lunch', timeOfDay: 'evening').dayPart, DayPart.evening);
    expect(decision('Work lunch', timeOfDay: DayPart.any).dayPart, isNull);
    expect(decision('Launch plan').dayPart, isNull);
  });

  test('used decisions leave "right now" until the next day', () {
    final used = decision('Lunch', reuseCount: 1, lastUsedAt: DateTime(2025, 6, 10, 11, 30));
    expect(decisionsFor(noon, [used]), isEmpty);
    expect(titles(decisionsFor(DateTime(2025, 6, 11, 12), [used])), ['Lunch']);
    // Added a moment ago, but never used.
    expect(titles(decisionsFor(noon, [decision('Lunch', lastUsedAt: noon)])), ['Lunch']);
  });

  test('feedback is only asked for within a day', () {
    final used = decision('Lunch').used(noon);
    expect(awaitingFeedback(noon.add(const Duration(hours: 3)), [used]), used);
    expect(awaitingFeedback(noon.add(const Duration(days: 2)), [used]), isNull);
  });

  test('the widget changes through the day and brings back used decisions tomorrow', () {
    final schedule = widgetSchedule(noon, [
      decision('Lunch', reuseCount: 1, lastUsedAt: noon),
      decision('Dinner'),
      decision('What to wear'),
    ]);
    expect(schedule.first.from, noon);
    expect(titles(schedule[0].decisions), ['What to wear']);
    expect(schedule[1].from, DateTime(2025, 6, 10, 16));
    expect(titles(schedule[1].decisions), ['Dinner', 'What to wear']);
    final tomorrowNoon = schedule.lastWhere((e) => !e.from.isAfter(DateTime(2025, 6, 11, 12)));
    expect(titles(tomorrowNoon.decisions), ['Lunch', 'What to wear']);
  });
}
