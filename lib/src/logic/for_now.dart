import '../domain/models/decision.dart';
import 'day_part.dart';

/// Best first: locked, then what has worked, then what gets used.
int _byUsefulness(Decision a, Decision b) {
  if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
  final byScore = b.successScore.compareTo(a.successScore);
  return byScore != 0 ? byScore : b.reuseCount.compareTo(a.reuseCount);
}

/// Decisions for the current part of the day that haven't been used in it yet.
List<Decision> decisionsFor(DateTime now, List<Decision> decisions) {
  final start = DayPart.startOf(now);
  return decisions
      .where((d) => d.dayPart == DayPart.at(now))
      // A new decision has its creation date as "last used".
      .where((d) => d.reuseCount == 0 || d.lastUsedAt.isBefore(start))
      .toList()
    ..sort(_byUsefulness);
}

/// The answer whose feedback is still wanted. Asking days later is pointless.
Decision? awaitingFeedback(DateTime now, List<Decision> decisions) {
  final waiting = decisions
      .where((d) => d.awaitingFeedbackFor != null && now.difference(d.lastUsedAt) < const Duration(days: 1))
      .toList()
    ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
  return waiting.firstOrNull;
}

/// What the home screen widget shows and from when, for the next two days. The
/// widget can't run this code itself while the app is closed.
///
/// Memories are left out: they hold codes and passwords, and a home screen is
/// easy for others to see.
List<({DateTime from, List<Decision> decisions})> widgetSchedule(DateTime now, List<Decision> decisions) {
  final schedule = <({DateTime from, List<Decision> decisions})>[];
  final end = now.add(const Duration(days: 2));
  for (var from = now; from.isBefore(end); from = DayPart.nextStart(from)) {
    final forNow = decisionsFor(from, decisions);
    // Fill up with decisions that aren't about a different part of the day.
    final others = decisions.where((d) => d.dayPart == null).toList()..sort(_byUsefulness);
    schedule.add((from: from, decisions: [...forNow, ...others].take(3).toList()));
  }
  return schedule;
}
