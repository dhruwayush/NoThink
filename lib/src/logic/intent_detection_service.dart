import 'search_text.dart';

enum UserIntent {
  decision, // User wants to make a choice (What should I eat?)
  recall,   // User wants specific info (What is the gate code?)
  ambiguous // Unclear, search everything
}

/// Guesses what a search is for, on the device and without any network call.
class IntentDetectionService {
  static const _decisionStarts = {'which', 'pick', 'choose'};
  static const _recallStarts = {'who', 'whose', 'where'};
  static const _recallWords = {'password', 'passwords', 'code', 'codes', 'wifi', 'detail', 'details', 'pin', 'pins'};

  UserIntent detectIntent(String query) {
    // Whole words only, so "shopping" isn't mistaken for a "pin" lookup.
    final words = tokenize(query.replaceAll('-', ''));
    if (words.isEmpty) return UserIntent.ambiguous;

    final startsLikeDecision = _decisionStarts.contains(words.first) ||
        (words.length > 1 && words.first == 'what' && (words[1] == 'should' || words[1] == 'to'));
    if (startsLikeDecision || words.contains('decision')) return UserIntent.decision;

    if (_recallStarts.contains(words.first) || words.any(_recallWords.contains)) return UserIntent.recall;

    return UserIntent.ambiguous;
  }
}
