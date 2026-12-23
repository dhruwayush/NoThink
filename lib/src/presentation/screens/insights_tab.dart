import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../models/saved_item.dart';
import '../providers/saved_items_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';

/// What the saved items have been used for. Only shows real counts.
class InsightsTab extends ConsumerWidget {
  const InsightsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ref.watch(savedItemsProvider).when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const LoadError(),
            data: (items) => _content(context, items),
          ),
    );
  }

  Widget _content(BuildContext context, List<SavedItem> items) {
    final text = Theme.of(context).textTheme;
    final decisions = items.where((i) => i.isDecision).toList();
    final memoryCount = items.length - decisions.length;
    final totalUses = decisions.fold(0, (sum, d) => sum + d.useCount);

    final mostUsed = decisions.where((d) => d.useCount > 0).toList()
      ..sort((a, b) => b.useCount.compareTo(a.useCount));

    final topicCounts = <String, int>{};
    for (final d in decisions) {
      final topic = d.decision!.category?.trim() ?? '';
      if (topic.isNotEmpty) topicCounts[topic] = (topicCounts[topic] ?? 0) + 1;
    }
    final topics = topicCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.only(top: 20, bottom: 24),
      children: [
        Text('Insights', style: text.titleLarge),
        const SizedBox(height: 28),
        if (totalUses > 0)
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'You skipped deciding again '),
              TextSpan(
                text: countOf(totalUses, 'time', 'times'),
                style: const TextStyle(color: AppTheme.decision),
              ),
              const TextSpan(text: '.'),
            ]),
            style: text.displaySmall,
          )
        else
          Text('No decisions reused yet.', style: text.displaySmall),
        const SizedBox(height: 12),
        Text(
          totalUses > 0
              ? '${countOf(decisions.length, 'decision', 'decisions')} and '
                  '${countOf(memoryCount, 'memory', 'memories')} saved.'
              : 'Open a saved decision and tap “Use this” each time you follow it. It gets counted here.',
          style: text.bodyLarge!.copyWith(color: AppTheme.textMuted),
        ),
        if (mostUsed.isNotEmpty) ...[
          const SizedBox(height: 36),
          Text('Most used', style: text.titleMedium),
          const SizedBox(height: 12),
          for (final item in mostUsed.take(5))
            Padding(padding: const EdgeInsets.only(bottom: 10), child: AnswerCard(item: item)),
        ],
        if (topics.isNotEmpty) ...[
          const SizedBox(height: 26),
          Text('Decisions by topic', style: text.titleMedium),
          const SizedBox(height: 4),
          for (final topic in topics)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(topic.key, style: text.bodyLarge),
              trailing: Text('${topic.value}', style: text.titleLarge),
            ),
        ],
      ],
    );
  }
}
