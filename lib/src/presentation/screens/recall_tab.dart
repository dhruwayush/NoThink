import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/recall_result.dart';
import '../models/saved_item.dart';
import '../providers/ai_suggestion_provider.dart';
import '../providers/query_provider.dart';
import '../providers/ranking_provider.dart';
import '../providers/saved_items_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

/// Search, with recently used items until something is typed.
class RecallTab extends ConsumerStatefulWidget {
  const RecallTab({super.key});

  @override
  ConsumerState<RecallTab> createState() => _RecallTabState();
}

class _RecallTabState extends ConsumerState<RecallTab> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clear() {
    _searchController.clear();
    ref.read(queryProvider.notifier).setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final query = ref.watch(queryProvider).trim();
    final isSearching = query.isNotEmpty;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(builder: (context, constraints) {
      // Leaves room for the list on small screens and above the keyboard.
      final isRoomy = constraints.maxHeight >= MediaQuery.textScalerOf(context).scale(500);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text('NoThink', style: text.titleLarge)),
                IconButton(
                  tooltip: 'Settings',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: isSearching || !isRoomy
                  ? const SizedBox(height: 12, width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 36, bottom: 24),
                      child: Text('What do you need\nto recall?', style: text.displaySmall),
                    ),
            ),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              style: text.bodyLarge,
              onChanged: ref.read(queryProvider.notifier).setQuery,
              decoration: InputDecoration(
                hintText: 'Lunch, gate code, Rohit…',
                prefixIcon: const Icon(Icons.search, color: AppTheme.textMuted),
                suffixIcon: isSearching
                    ? IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close), onPressed: _clear)
                    : null,
              ),
            ),
            Expanded(child: isSearching ? _Results(query: query) : const _Recent()),
            if (!isSearching && isRoomy)
              const Padding(padding: EdgeInsets.only(top: 8, bottom: 16), child: AddButtons()),
          ],
        ),
      );
    });
  }
}

class _Recent extends ConsumerWidget {
  const _Recent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(savedItemsProvider).when(
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const LoadError(),
          data: (items) {
            if (items.isEmpty) {
              return const ScreenMessage(
                title: 'Nothing saved yet',
                body: 'Save a decision you keep repeating, like what to have for lunch, '
                    'or a detail you keep forgetting, like a gate code.',
              );
            }
            DateTime lastTouched(SavedItem item) => item.lastUsedAt ?? item.createdAt;
            final recent = [...items]..sort((a, b) => lastTouched(b).compareTo(lastTouched(a)));
            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 28, bottom: 12),
              children: [
                Text('Recent', style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 12),
                for (final item in recent.take(5))
                  Padding(padding: const EdgeInsets.only(bottom: 10), child: AnswerCard(item: item)),
              ],
            );
          },
        );
  }
}

class _Results extends ConsumerWidget {
  final String query;
  const _Results({required this.query});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // While loading, the value still belongs to the previous search, so hide it.
    final suggestionAsync = ref.watch(aiSuggestionProvider);
    final suggestion = suggestionAsync.isLoading ? null : suggestionAsync.valueOrNull;

    return ref.watch(rankingProvider).when(
          skipLoadingOnReload: true, // Keep showing results while typing
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const LoadError(),
          data: (results) {
            if (results.isEmpty && suggestion == null) {
              return ScreenMessage(
                title: 'Nothing saved for “$query”',
                body: 'Save it now and it will be here next time.',
                action: AddButtons(prompt: query),
              );
            }
            final items = [
              for (final result in results)
                switch (result) {
                  ValDecision(:final decision) => SavedItem.decision(decision),
                  ValMemory(:final memory) => SavedItem.memory(memory),
                  ValSuggestion() => null,
                },
            ].nonNulls.toList();
            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 16, bottom: 24),
              children: [
                for (final (index, item) in items.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AnswerCard(key: ValueKey(item.source), item: item, featured: index == 0),
                  ),
                // Last, so its late arrival never moves a card being tapped.
                if (suggestion != null) _Suggestion(suggestion),
              ],
            );
          },
        );
  }
}

class _Suggestion extends StatelessWidget {
  final String suggestion;
  const _Suggestion(this.suggestion);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppTheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text('AI suggestion', style: text.labelMedium)),
            ],
          ),
          const SizedBox(height: 8),
          Text(suggestion, style: text.bodyLarge),
        ],
      ),
    );
  }
}
