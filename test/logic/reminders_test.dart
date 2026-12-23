import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/data/services/reminder_service.dart';
import 'package:nothink/src/logic/reminders.dart';

import '../support/fakes.dart';

void main() {
  final now = DateTime(2025, 6, 10, 12);

  group('findDate', () {
    DateTime? date(String text) => findDate(text, now)?.date;

    test('reads dates written with a month name', () {
      for (final text in ['4 March', '4th of march', 'Mar 4', 'March 4th', 'on 04 Mar.']) {
        expect(date(text), DateTime(2026, 3, 4), reason: text);
      }
      expect(date('12 June 2027'), DateTime(2027, 6, 12));
      expect(date('June 12, 2027'), DateTime(2027, 6, 12));
      expect(date('today, 10 June'), DateTime(2025, 6, 10));
    });

    test('ignores what is not a usable date', () {
      for (final text in ['4/3', '31 April', '0 May', 'March 2026', 'may be 4', 'room 12 marble', '4 March 2020']) {
        expect(date(text), isNull, reason: text);
      }
    });

    test('birthdays repeat every year, even with a birth year', () {
      final found = findDate("Rohit's birthday 4 March 1990", now)!;
      expect((found.date, found.yearly, found.isEvent), (DateTime(2026, 3, 4), true, true));
      expect(findDate('Rent due 4 July', now)!.isEvent, isTrue);
      expect(findDate('Rohit joined 4 July', now)!.isEvent, isFalse);
    });
  });

  group('noticesFor', () {
    List<(DateTime, int, bool)> notices(DateTime on, {bool yearly = false, int daysBefore = 1, DateTime? setAt}) => [
          for (final n in noticesFor(
              memory('a', 'b', remindOn: on, yearly: yearly, daysBefore: daysBefore, remindSetAt: setAt ?? now), now))
            (n.at, n.daysBefore, n.repeatsYearly),
        ];

    test('comes at 9 on the chosen day', () {
      expect(notices(DateTime(2025, 7, 1)), [(DateTime(2025, 6, 30, 9), 1, false)]);
      expect(notices(DateTime(2025, 7, 1), daysBefore: 0), [(DateTime(2025, 7, 1, 9), 0, false)]);
      expect(notices(DateTime(2025, 7, 1), daysBefore: 7), [(DateTime(2025, 6, 24, 9), 7, false)]);
    });

    test('uses the day itself when it is too late for the day before', () {
      expect(notices(DateTime(2025, 6, 11)), [(DateTime(2025, 6, 11, 9), 0, false)]);
      expect(notices(DateTime(2025, 6, 11), yearly: true), [
        (DateTime(2025, 6, 11, 9), 0, false),
        (DateTime(2026, 6, 10, 9), 1, true),
      ]);
    });

    test('does not repeat on the day after a reminder that already came', () {
      final setAt = DateTime(2025, 6, 1);
      expect(notices(DateTime(2025, 6, 11), setAt: setAt), isEmpty);
      expect(notices(DateTime(2025, 6, 11), yearly: true, setAt: setAt), [(DateTime(2026, 6, 10, 9), 1, true)]);
    });

    test('yearly dates move to next year, past ones stop', () {
      expect(notices(DateTime(2020, 3, 4), yearly: true), [(DateTime(2026, 3, 3, 9), 1, true)]);
      expect(notices(DateTime(2025, 3, 4)), isEmpty);
    });

    test('29 February falls on the 28th in other years', () {
      expect(notices(DateTime(2024, 2, 29), yearly: true, daysBefore: 0), [(DateTime(2026, 2, 28, 9), 0, true)]);
    });

    test('nothing without a reminder', () => expect(noticesFor(memory('a', 'b'), now), isEmpty));
  });

  test('the notification says when, and nothing private', () {
    final notice = noticesFor(memory('Rohit', 'secret', remindOn: DateTime(2025, 7, 1)), now).single;
    expect(describeNotice(notice), 'Tomorrow, 1 July');
  });
}
