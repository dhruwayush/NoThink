import '../domain/models/context_memory.dart';

const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];

const _monthPattern = r'(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|'
    r'sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
const _dayPattern = r'(\d{1,2})(?:st|nd|rd|th)?';
const _yearPattern = r'(?:,?\s+(\d{4}))?\b';

final _dayFirst = RegExp('\\b$_dayPattern\\s+(?:of\\s+)?$_monthPattern\\b$_yearPattern', caseSensitive: false);
final _monthFirst = RegExp('\\b$_monthPattern\\s+$_dayPattern\\b$_yearPattern', caseSensitive: false);
final _yearlyWords = RegExp(r'\b(birthdays?|bday|anniversary|anniversaries)\b', caseSensitive: false);
final _deadlineWords =
    RegExp(r'\b(expires?|expiry|due|renew(?:al)?|deadline|appointment|exam|ends?)\b', caseSensitive: false);

/// A date found in something the user wrote.
class FoundDate {
  /// The next time this date comes round.
  final DateTime date;
  final bool yearly;

  /// The text is about an event worth a reminder, like a birthday or a renewal.
  final bool isEvent;

  const FoundDate(this.date, {this.yearly = false, this.isEvent = false});
}

/// Finds a date such as "4 March" or "March 4, 2027". Dates written only in
/// numbers are ignored, because 4/3 means different days in different countries.
FoundDate? findDate(String text, DateTime now) {
  final dayFirst = _dayFirst.firstMatch(text);
  final monthFirst = dayFirst == null ? _monthFirst.firstMatch(text) : null;
  final match = dayFirst ?? monthFirst;
  if (match == null) return null;

  final day = int.parse(match[dayFirst != null ? 1 : 2]!);
  final month = _months.indexOf(match[dayFirst != null ? 2 : 1]!.toLowerCase().substring(0, 3)) + 1;
  final year = int.tryParse(match[3] ?? '');
  // 2024 is a leap year, so 29 February is allowed.
  if (day < 1 || DateTime(2024, month, day).month != month) return null;

  final yearly = _yearlyWords.hasMatch(text);
  if (yearly || year == null) {
    final date = _nextOccurrence(month, day, now);
    return FoundDate(date, yearly: yearly, isEvent: yearly || _deadlineWords.hasMatch(text));
  }
  final date = _dayIn(year, month, day);
  if (date.isBefore(DateTime(now.year, now.month, now.day))) return null;
  return FoundDate(date, isEvent: _deadlineWords.hasMatch(text));
}

/// 29 February falls on the 28th in other years.
DateTime _dayIn(int year, int month, int day) {
  final date = DateTime(year, month, day);
  return date.month == month ? date : DateTime(year, month + 1, 0);
}

DateTime _nextOccurrence(int month, int day, DateTime now) {
  final thisYear = _dayIn(now.year, month, day);
  final today = DateTime(now.year, now.month, now.day);
  return thisYear.isBefore(today) ? _dayIn(now.year + 1, month, day) : thisYear;
}

/// One notification to schedule.
class ReminderNotice {
  static const _hour = 9;

  final DateTime at;
  final DateTime eventDate;
  final int daysBefore;

  /// Comes back on the same date every year, even if the app is never opened.
  final bool repeatsYearly;

  const ReminderNotice._(this.at, this.eventDate, this.daysBefore, {this.repeatsYearly = false});

  factory ReminderNotice._for(DateTime event, int daysBefore, {bool repeatsYearly = false}) => ReminderNotice._(
        DateTime(event.year, event.month, event.day - daysBefore, _hour),
        event,
        daysBefore,
        repeatsYearly: repeatsYearly,
      );
}

/// When to notify about [memory]. If the reminder was set too late for the chosen
/// notice, it comes on the day itself instead.
List<ReminderNotice> noticesFor(ContextMemory memory, DateTime now) {
  final on = memory.remindOn;
  if (on == null) return const [];

  final event = memory.remindYearly ? _nextOccurrence(on.month, on.day, now) : DateTime(on.year, on.month, on.day);
  final notice = ReminderNotice._for(event, memory.remindDaysBefore, repeatsYearly: memory.remindYearly);
  if (notice.at.isAfter(now)) return [notice];

  final wasSetTooLate = memory.remindSetAt?.isAfter(notice.at) ?? false;
  final onTheDay = ReminderNotice._for(event, 0);
  return [
    if (wasSetTooLate && onTheDay.at.isAfter(now)) onTheDay,
    if (memory.remindYearly)
      ReminderNotice._for(_dayIn(event.year + 1, on.month, on.day), memory.remindDaysBefore, repeatsYearly: true),
  ];
}
