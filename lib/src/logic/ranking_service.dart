import 'dart:math';

import '../domain/models/decision.dart';
import '../domain/models/context_memory.dart';
import '../domain/models/recall_result.dart';
import 'choices.dart';
import 'intent_detection_service.dart';
import 'search_text.dart';

/// Searches saved decisions and memories. Runs entirely on the device.
class RankingService {
  // How much a match counts, by where it was found.
  static const _nameWeight = 1.0;
  static const _tagWeight = 0.7;
  static const _bodyWeight = 0.5;

  // Relevance is 0-1. These boosts order results that match about equally well.
  static const _intentBoost = 0.2;
  static const _lockedBoost = 0.25;
  static const _maxReuseBoost = 0.1;
  static const _maxFeedbackBoost = 0.15;

  final _intentService = IntentDetectionService();

  List<RecallResult> rank({
    required String query,
    required List<Decision> decisions,
    required List<ContextMemory> memories,
  }) {
    final terms = queryTerms(query);
    if (terms.isEmpty) return _defaults(decisions, memories);

    final intent = _intentService.detectIntent(query);
    final scored = <({RecallResult result, double score})>[];

    for (final d in decisions) {
      final relevance = _relevance(terms, [
        (d.title, _nameWeight),
        (d.category ?? '', _tagWeight),
        for (final tag in d.contextTags) (tag, _tagWeight),
        for (final choice in d.choices) (choice, _bodyWeight),
      ]);
      if (relevance == 0) continue;
      scored.add((
        result: RecallResult.valDecision(d),
        score: relevance +
            (intent == UserIntent.decision ? _intentBoost : 0) +
            (d.isDefault ? _lockedBoost : 0) +
            min(d.reuseCount * 0.01, _maxReuseBoost) +
            d.successScore * _maxFeedbackBoost,
      ));
    }

    for (final m in memories) {
      final relevance = _relevance(terms, [
        (m.entityName, _nameWeight),
        for (final tag in m.tags) (tag, _tagWeight),
        (m.memory, _bodyWeight),
      ]);
      if (relevance == 0) continue;
      scored.add((
        result: RecallResult.valMemory(m),
        score: relevance +
            (intent == UserIntent.recall ? _intentBoost : 0) +
            switch (m.priority.toLowerCase()) { 'high' => 0.1, 'medium' => 0.05, _ => 0.0 },
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return [for (final s in scored) s.result];
  }

  /// Average, over the search words, of each word's best match in any field.
  double _relevance(List<String> terms, List<(String, double)> fields) {
    final indexed = [for (final (text, weight) in fields) (fieldTerms(text), weight)];
    var total = 0.0;
    for (final term in terms) {
      var best = 0.0;
      for (final (words, weight) in indexed) {
        for (final word in words) {
          best = max(best, termSimilarity(term, word) * weight);
        }
      }
      total += best;
    }
    return total / terms.length;
  }

  /// Shown before the user has typed anything.
  List<RecallResult> _defaults(List<Decision> decisions, List<ContextMemory> memories) {
    final topDecisions = [...decisions]..sort((a, b) => b.reuseCount.compareTo(a.reuseCount));
    final recentMemories = [...memories]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [
      ...topDecisions.take(3).map((d) => RecallResult.valDecision(d)),
      ...recentMemories.take(3).map((m) => RecallResult.valMemory(m)),
    ];
  }
}
