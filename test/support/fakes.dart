import 'package:nothink/src/data/services/open_router_service.dart';
import 'package:nothink/src/domain/models/context_memory.dart';
import 'package:nothink/src/domain/models/decision.dart';
import 'package:nothink/src/domain/repositories/i_context_memory_repository.dart';
import 'package:nothink/src/domain/repositories/i_decision_repository.dart';

final _date = DateTime(2025);

Decision decision(
  String title, {
  String choice = 'x',
  String? category,
  bool locked = false,
  int reuseCount = 0,
  DateTime? lastUsedAt,
}) =>
    Decision(
      id: title,
      userId: 'u',
      title: title,
      finalChoice: choice,
      category: category,
      isDefault: locked,
      reuseCount: reuseCount,
      createdAt: _date,
      lastUsedAt: lastUsedAt ?? _date,
    );

ContextMemory memory(String name, String text, {List<String> tags = const []}) => ContextMemory(
      id: name,
      userId: 'u',
      entityType: 'thing',
      entityName: name,
      memory: text,
      tags: tags,
      createdAt: _date,
    );

class FakeDecisionRepository implements IDecisionRepository {
  final Map<String, Decision> items;
  FakeDecisionRepository([List<Decision> initial = const []]) : items = {for (final d in initial) d.id: d};

  @override
  Future<List<Decision>> getAllDecisions() async => items.values.toList();
  @override
  Future<void> saveDecision(Decision decision) async => items[decision.id] = decision;
  @override
  Future<void> updateDecision(Decision decision) async => items[decision.id] = decision;
  @override
  Future<void> deleteDecision(String id) async => items.remove(id);
  @override
  Future<void> deleteAll() async => items.clear();
  @override
  Future<void> syncWithRemote() async {}
}

class FakeMemoryRepository implements IContextMemoryRepository {
  final Map<String, ContextMemory> items;
  FakeMemoryRepository([List<ContextMemory> initial = const []]) : items = {for (final m in initial) m.id: m};

  @override
  Future<List<ContextMemory>> getAllMemories() async => items.values.toList();
  @override
  Future<void> saveMemory(ContextMemory memory) async => items[memory.id] = memory;
  @override
  Future<void> updateMemory(ContextMemory memory) async => items[memory.id] = memory;
  @override
  Future<void> deleteMemory(String id) async => items.remove(id);
  @override
  Future<void> deleteAll() async => items.clear();
  @override
  Future<void> syncWithRemote() async {}
}

/// Records what would have been sent to the AI.
class FakeAiService implements OpenRouterService {
  final String? intent;
  FakeAiService({this.intent});

  final classified = <String>[];
  final recommended = <String>[];
  List<Map<String, dynamic>> lastHistory = [];

  int get callCount => classified.length + recommended.length;

  @override
  Future<String?> classifyIntent(String query) async {
    classified.add(query);
    return intent;
  }

  @override
  Future<String?> getDecisionRecommendation(
    String query,
    List<Map<String, dynamic>> history,
    List<Map<String, dynamic>> memories,
  ) async {
    recommended.add(query);
    lastHistory = history;
    return 'AI: $query';
  }
}
