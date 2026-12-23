/// Text helpers shared by intent detection and ranking.
library;

/// Words that carry no meaning for matching. Leave out words that could also be
/// a name or topic (e.g. "will"): an unmatched word only lowers the score.
const _fillerWords = {
  'a', 'about', 'am', 'an', 'and', 'any', 'are', 'at', 'be', 'can', 'choose', //
  'could', 'did', 'do', 'does', 'find', 'for', 'get', 'give', 'had', 'has',
  'have', 'how', 'i', 'im', 'in', 'is', 'it', 'its', 'me', 'my', 'need', 'of',
  'on', 'or', 'our', 'pick', 'please', 'recommend', 'remember', 'remind', 's',
  'shall', 'should', 'show', 'some', 'suggest', 't', 'tell', 'that', 'the',
  'this', 'to', 'want', 'was', 'we', 'were', 'what', 'whats', 'when', 'where',
  'which', 'who', 'whose', 'why', 'with', 'would', 'you', 'your',
};

// \p{M} keeps combining marks, which scripts such as Devanagari need.
final _separators = RegExp(r'[^\p{L}\p{N}\p{M}]+', unicode: true);

/// Lowercase words of [text], in order. Punctuation and hyphens split words.
List<String> tokenize(String text) =>
    text.toLowerCase().split(_separators).where((t) => t.isNotEmpty).toList();

/// Words of a search worth matching on. "Wi-Fi" is treated as "wifi".
/// If the query is only filler words, they are all kept.
List<String> queryTerms(String query) {
  final tokens = tokenize(query.replaceAll('-', '')).toSet().toList();
  final terms = tokens.where((t) => !_fillerWords.contains(t)).toList();
  return terms.isEmpty ? tokens : terms;
}

/// Whether [text] has any word other than filler such as "this" or "it".
bool hasMeaning(String text) => tokenize(text).any((t) => !_fillerWords.contains(t));

/// Words of a stored field. Hyphenated words are found joined or split.
Set<String> fieldTerms(String text) => {
      ...tokenize(text),
      if (text.contains('-')) ...tokenize(text.replaceAll('-', '')),
    };

/// How well a search word matches a stored word, from 0 (no match) to 1.
double termSimilarity(String queryTerm, String fieldTerm) {
  if (queryTerm == fieldTerm) return 1.0;
  if (_singular(queryTerm) == _singular(fieldTerm)) return 0.9;
  // Covers partly typed words: "pass" -> "password".
  if (fieldTerm.startsWith(queryTerm)) return 0.7;
  // Short fragments match too much: "pin" is inside "shopping".
  if (queryTerm.length >= 4 && fieldTerm.contains(queryTerm)) return 0.4;
  return 0.0;
}

String _singular(String word) =>
    word.length > 3 && word.endsWith('s') && !word.endsWith('ss') ? word.substring(0, word.length - 1) : word;
