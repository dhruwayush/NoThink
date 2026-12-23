import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/open_router_service.dart';
import '../../logic/intent_detection_service.dart';
import '../../logic/quick_add.dart';
import 'decision_provider.dart';
import 'memory_provider.dart';
import 'query_provider.dart';
import 'settings_provider.dart';

/// How long typing must pause before a search is sent to the AI.
const aiSuggestionDelay = Duration(milliseconds: 600);

final aiServiceProvider = Provider<OpenRouterService>((ref) => OpenRouterService());

/// AI suggestion for the current search, or null if there is none.
/// Nothing is sent anywhere while AI is switched off in Settings.
final aiSuggestionProvider = FutureProvider.autoDispose<String?>((ref) async {
  final aiEnabled = ref.watch(settingsProvider.select((s) => s.aiProcessingMode));
  final query = ref.watch(queryProvider.select((q) => q.trim()));
  if (!aiEnabled || query.isEmpty) return null;
  // Something being saved isn't a question, and it could be private.
  if (parseQuickAdd(query) != null) return null;

  final intent = IntentDetectionService().detectIntent(query);
  if (intent == UserIntent.recall) return null;
  if (intent == UserIntent.ambiguous && !query.contains(' ')) return null;

  // Set when the query or the AI switch changes, or the screen closes.
  var cancelled = false;
  ref.onDispose(() => cancelled = true);

  await Future<void>.delayed(aiSuggestionDelay);
  if (cancelled) return null;

  // read, not watch: editing an item shouldn't trigger another paid AI call.
  final decisions = await ref.read(decisionsProvider.future);
  if (cancelled || decisions.isEmpty) return null;
  final memories = await ref.read(memoriesProvider.future);
  if (cancelled) return null;

  final ai = ref.read(aiServiceProvider);
  if (intent == UserIntent.ambiguous) {
    final aiIntent = await ai.classifyIntent(query);
    if (cancelled || aiIntent != 'DECISION') return null;
  }

  final recent = [...decisions]..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
  return ai.getDecisionRecommendation(
    query,
    [
      for (final d in recent.take(10)) {'title': d.title, 'choice': d.finalChoice, 'tags': d.contextTags},
    ],
    [
      for (final m in memories) {'entity': m.entityName, 'content': m.memory, 'tags': m.tags},
    ],
  );
});
