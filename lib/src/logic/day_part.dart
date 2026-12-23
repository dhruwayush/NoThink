import '../domain/models/decision.dart';
import 'search_text.dart';

/// A part of the day a decision can belong to.
enum DayPart {
  morning('Morning', 5),
  midday('Midday', 11),
  evening('Evening', 16),
  night('Night', 22);

  const DayPart(this.label, this.startHour);

  final String label;
  final int startHour;

  /// Stored when a decision belongs to no particular time.
  static const any = 'any';

  static DayPart at(DateTime time) => values.lastWhere((p) => time.hour >= p.startHour, orElse: () => night);

  /// When the part of the day that contains [time] began.
  static DateTime startOf(DateTime time) {
    final startedYesterday = time.hour < morning.startHour;
    return DateTime(time.year, time.month, time.day - (startedYesterday ? 1 : 0), at(time).startHour);
  }

  /// When the next part of the day begins.
  static DateTime nextStart(DateTime time) {
    if (time.hour >= night.startHour) return DateTime(time.year, time.month, time.day + 1, morning.startHour);
    final next = values.firstWhere((p) => time.hour < p.startHour);
    return DateTime(time.year, time.month, time.day, next.startHour);
  }

  static const _words = {
    'breakfast': morning,
    'morning': morning,
    'lunch': midday,
    'noon': midday,
    'midday': midday,
    'afternoon': midday,
    'dinner': evening,
    'supper': evening,
    'evening': evening,
    'tonight': evening,
    'night': night,
    'bedtime': night,
  };

  /// The part of the day named in [text], such as midday for "Lunch at work".
  static DayPart? mentionedIn(String text) => tokenize(text).map((w) => _words[w]).nonNulls.firstOrNull;
}

extension DecisionTime on Decision {
  /// The part of the day this decision is for, if any.
  DayPart? get dayPart => switch (timeOfDay) {
        null => DayPart.mentionedIn(title),
        final name => DayPart.values.asNameMap()[name],
      };
}
