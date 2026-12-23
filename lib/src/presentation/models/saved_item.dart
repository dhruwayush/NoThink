import '../../domain/models/context_memory.dart';
import '../../domain/models/decision.dart';

/// A decision or a memory, in the shape the screens show it:
/// a short prompt and the answer to it.
class SavedItem {
  final Decision? decision;
  final ContextMemory? memory;

  const SavedItem.decision(Decision this.decision) : memory = null;
  const SavedItem.memory(ContextMemory this.memory) : decision = null;

  bool get isDecision => decision != null;

  /// What the detail screen expects.
  Object get source => decision ?? memory!;

  String get id => decision?.id ?? memory!.id;
  String get prompt => decision?.title ?? memory!.entityName;
  String get answer => decision?.finalChoice ?? memory!.memory;
  int get choiceCount => 1 + (decision?.otherChoices.length ?? 0);
  bool get isLocked => decision?.isDefault ?? false;
  int get useCount => decision?.reuseCount ?? 0;
  DateTime get createdAt => decision?.createdAt ?? memory!.createdAt;

  /// Null for a memory that hasn't been used yet.
  DateTime? get lastUsedAt => decision == null ? memory!.lastTriggered : decision!.lastUsedAt;

  List<String> get tags => decision == null
      ? memory!.tags
      : [if (decision!.category?.trim().isNotEmpty ?? false) decision!.category!, ...decision!.contextTags];
}

/// "1 decision", "3 decisions".
String countOf(int count, String singular, String plural) => '$count ${count == 1 ? singular : plural}';
