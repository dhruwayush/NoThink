import 'dart:math';
import '../domain/models/decision.dart';

/// Decisions with several answers, and learning which decisions work.
extension Choices on Decision {
  /// Every answer, the current one first.
  List<String> get choices => [finalChoice, ...otherChoices];

  /// The same decision with a different answer as the current one.
  Decision withNextChoice([Random? random]) {
    if (otherChoices.isEmpty) return this;
    final next = pickRandomly ? (random ?? Random()).nextInt(otherChoices.length) : 0;
    return copyWith(
      finalChoice: otherChoices[next],
      // The current answer goes to the back of the queue.
      otherChoices: [...otherChoices.sublist(0, next), ...otherChoices.sublist(next + 1), finalChoice],
    );
  }

  /// After following the current answer. The next one is lined up for next time.
  Decision used(DateTime now) => withNextChoice().copyWith(
        lastUsedAt: now,
        reuseCount: reuseCount + 1,
        awaitingFeedbackFor: finalChoice,
      );

  Decision rated({required bool worked}) => copyWith(
        successScore: (successScore + (worked ? 0.25 : -0.25)).clamp(-1.0, 1.0),
        awaitingFeedbackFor: null,
      );
}

/// Splits "dal or roti or khichdi" into separate answers. "/" and "|" work too.
/// Commas don't, because they are common inside a single answer.
List<String> splitChoices(String text) => distinctChoices(text.split(RegExp(r'\s+or\s+|\s+/\s+|\|', caseSensitive: false)));

/// Trims answers and drops empty and repeated ones.
List<String> distinctChoices(Iterable<String> choices) {
  final seen = <String>{};
  return [
    for (final choice in choices.map((c) => c.trim()))
      if (choice.isNotEmpty && seen.add(choice.toLowerCase())) choice,
  ];
}
