import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/saved_item.dart';
import 'decision_provider.dart';
import 'memory_provider.dart';

/// Every decision and memory, newest first.
final savedItemsProvider = Provider.autoDispose<AsyncValue<List<SavedItem>>>((ref) {
  final decisions = ref.watch(decisionsProvider);
  final memories = ref.watch(memoriesProvider);
  if (decisions.hasError) return AsyncError(decisions.error!, decisions.stackTrace!);
  if (memories.hasError) return AsyncError(memories.error!, memories.stackTrace!);
  if (!decisions.hasValue || !memories.hasValue) return const AsyncLoading();

  return AsyncData([
    ...decisions.requireValue.map(SavedItem.decision),
    ...memories.requireValue.map(SavedItem.memory),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
});
