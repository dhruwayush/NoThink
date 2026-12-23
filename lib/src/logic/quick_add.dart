import 'choices.dart';
import 'day_part.dart';
import 'intent_detection_service.dart';
import 'reminders.dart';
import 'search_text.dart';

/// Something to save, written on one line like "lunch = dal and rice".
class QuickAdd {
  final String prompt;
  final String answer;

  /// Written with "=", so it can't be a search.
  final bool isExplicit;

  /// Best guess at which kind it is. The user can change it.
  final bool looksLikeDecision;

  const QuickAdd({
    required this.prompt,
    required this.answer,
    required this.isExplicit,
    required this.looksLikeDecision,
  });

  /// The answers, if this is saved as a decision.
  List<String> get choices => splitChoices(answer);
}

const _questionWords = {
  'what', 'whats', 'who', 'whos', 'whose', 'where', 'wheres', 'when', 'whens', 'which', 'why', 'how', //
  'is', 'are', 'do', 'does', 'did', 'should', 'shall', 'can', 'could', 'would', 'will',
};

final _equals = RegExp(r'\s*=\s*|\s+equals\s+', caseSensitive: false);
final _verb = RegExp(r'\s+(?:is|are)\s+', caseSensitive: false);
final _opening = RegExp(
  r'^(?:please\s+)?(?:(?:remember|save|note)\s+(?:that\s+)?)?(?:(?:the|my|our)\s+)?',
  caseSensitive: false,
);

/// Reads [text] as something to save, or returns null if it's a search.
QuickAdd? parseQuickAdd(String text) {
  final line = text.trim();
  if (line.contains('\n')) return null;

  // A web address can contain "=".
  final equals = line.contains('://') ? null : _equals.firstMatch(line);
  final split = equals ?? _verb.firstMatch(line);
  if (split == null) return null;

  final prompt = line.substring(0, split.start).replaceFirst(_opening, '').trim();
  final answer = line.substring(split.end).trim();
  if (prompt.isEmpty || answer.isEmpty) return null;

  if (equals == null) {
    // "what is…", "whats" and "What's" are questions.
    final firstWord = line.toLowerCase().split(RegExp(r'\s+')).first.replaceAll(RegExp("['’]"), '');
    if (_questionWords.contains(firstWord) || line.endsWith('?')) return null;
    // "This is…" doesn't say what it is about.
    if (!hasMeaning(prompt)) return null;
  }

  return QuickAdd(
    prompt: _capitalized(prompt),
    answer: answer,
    isExplicit: equals != null,
    looksLikeDecision: _looksLikeDecision(prompt, answer, explicit: equals != null),
  );
}

bool _looksLikeDecision(String prompt, String answer, {required bool explicit}) {
  if (IntentDetectionService().detectIntent(prompt) == UserIntent.recall) return false;
  if (RegExp(r'\d{3,}').hasMatch(answer) || findDate('$prompt $answer', DateTime.now()) != null) return false;
  if (DayPart.mentionedIn(prompt) != null) return true;
  return explicit;
}

/// Leaves names like "iPhone" as they were written. Answers are never changed,
/// because they can be passwords.
String _capitalized(String text) {
  final firstWord = text.split(RegExp(r'\s')).first;
  return firstWord == firstWord.toLowerCase() ? text[0].toUpperCase() + text.substring(1) : text;
}
