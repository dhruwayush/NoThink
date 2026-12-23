import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/voice_input.dart';
import '../../domain/models/recall_result.dart';
import '../../logic/quick_add.dart';
import '../models/saved_item.dart';
import '../providers/ai_suggestion_provider.dart';
import '../providers/device_providers.dart';
import '../providers/query_provider.dart';
import '../providers/ranking_provider.dart';
import '../providers/saved_items_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';
import '../widgets/feedback_card.dart';
import '../widgets/quick_add_card.dart';
import 'settings_screen.dart';

/// One box to search or save, by typing or speaking. Until it's used, shows what
/// fits this time of day and what was used recently.
class RecallTab extends ConsumerStatefulWidget {
  const RecallTab({super.key});

  @override
  ConsumerState<RecallTab> createState() => RecallTabState();
}

class RecallTabState extends ConsumerState<RecallTab> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _quickAddKey = GlobalKey<QuickAddCardState>();
  late final VoiceInput _voice = ref.read(voiceInputProvider);
  bool _isListening = false;

  @override
  void dispose() {
    if (_isListening) {
      _isListening = false; // Ignore whatever it still reports
      _voice.stop();
    }
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _setText(String text) {
    _searchController.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    ref.read(queryProvider.notifier).setQuery(text);
  }

  void focusSearch() {
    _setText('');
    _searchFocus.requestFocus();
  }

  Future<void> startVoice() async {
    if (_isListening) return;
    _searchFocus.unfocus();
    _setText('');
    setState(() => _isListening = true);
    final result = await _voice.start(
      onText: (text) {
        if (mounted && _isListening) _setText(text);
      },
      onStopped: () {
        if (!mounted || !_isListening) return;
        setState(() => _isListening = false);
        if (_searchController.text.isEmpty) showMessage(context, "Didn't catch that. Try again.");
      },
    );
    if (result == VoiceStart.listening || !mounted) return;
    setState(() => _isListening = false);
    showMessage(context, "Voice isn't available. Check that NoThink can use the microphone and that your phone has voice typing.");
  }

  /// Takes the text away from voice input, because the user is editing it.
  void _stopVoice() {
    if (!_isListening) return;
    setState(() => _isListening = false);
    _voice.stop();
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
              focusNode: _searchFocus,
              textInputAction: TextInputAction.search,
              style: text.bodyLarge,
              onTap: _stopVoice,
              onChanged: (value) {
                _stopVoice();
                ref.read(queryProvider.notifier).setQuery(value);
              },
              onSubmitted: (value) {
                if (parseQuickAdd(value)?.isExplicit ?? false) _quickAddKey.currentState?.submit();
              },
              decoration: InputDecoration(
                hintText: _isListening ? 'Listening…' : 'Search, or lunch = dal',
                prefixIcon: const Icon(Icons.search, color: AppTheme.textMuted),
                suffixIcon: _isListening
                    ? IconButton(
                        tooltip: 'Stop listening',
                        icon: const Icon(Icons.stop_circle_outlined, color: AppTheme.decision),
                        onPressed: _voice.stop,
                      )
                    : isSearching
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close),
                            onPressed: () => _setText(''),
                          )
                        : IconButton(tooltip: 'Speak', icon: const Icon(Icons.mic_none), onPressed: startVoice),
              ),
            ),
            Expanded(
              child: isSearching
                  ? _Results(query: query, quickAddKey: _quickAddKey, onSaved: () => _setText(''))
                  : const _Recent(),
            ),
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
                    'or a detail you keep forgetting, like a gate code. '
                    'You can type “lunch = dal” above, or say it.',
              );
            }
            final text = Theme.of(context).textTheme;
            final feedback = ref.watch(feedbackProvider);
            final forNow = ref.watch(forNowProvider).take(2).map(SavedItem.decision).toList();
            final shownIds = {for (final item in forNow) item.id};
            DateTime lastTouched(SavedItem item) => item.lastUsedAt ?? item.createdAt;
            final recent = items.where((i) => !shownIds.contains(i.id)).toList()
              ..sort((a, b) => lastTouched(b).compareTo(lastTouched(a)));
            Widget card(SavedItem item, {bool featured = false}) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AnswerCard(key: ValueKey(item.id), item: item, featured: featured),
                );
            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 28, bottom: 12),
              children: [
                if (feedback != null)
                  Padding(padding: const EdgeInsets.only(bottom: 24), child: FeedbackCard(decision: feedback)),
                if (forNow.isNotEmpty) ...[
                  Text('Right now', style: text.labelMedium),
                  const SizedBox(height: 12),
                  for (final (index, item) in forNow.indexed) card(item, featured: index == 0),
                  const SizedBox(height: 14),
                ],
                if (recent.isNotEmpty) ...[
                  Text('Recent', style: text.labelMedium),
                  const SizedBox(height: 12),
                  for (final item in recent.take(5 - forNow.length)) card(item),
                ],
              ],
            );
          },
        );
  }
}

class _Results extends ConsumerWidget {
  final String query;
  final GlobalKey<QuickAddCardState> quickAddKey;
  final VoidCallback onSaved;
  const _Results({required this.query, required this.quickAddKey, required this.onSaved});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // While loading, the value still belongs to the previous search, so hide it.
    final suggestionAsync = ref.watch(aiSuggestionProvider);
    final suggestion = suggestionAsync.isLoading ? null : suggestionAsync.valueOrNull;
    final quickAdd = parseQuickAdd(query);

    return ref.watch(rankingProvider).when(
          skipLoadingOnReload: true, // Keep showing results while typing
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const LoadError(),
          data: (results) {
            if (results.isEmpty && suggestion == null && quickAdd == null) {
              return ScreenMessage(
                title: 'Nothing saved for “$query”',
                body: 'Save it now and it will be here next time.',
                action: AddButtons(prompt: query),
              );
            }
            final items = [
              // Matches for "lunch = dal" would only get in the way.
              for (final result in (quickAdd?.isExplicit ?? false) ? const <RecallResult>[] : results)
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
                if (quickAdd != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: QuickAddCard(key: quickAddKey, entry: quickAdd, onSaved: onSaved),
                  ),
                for (final (index, item) in items.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AnswerCard(key: ValueKey(item.id), item: item, featured: index == 0 && quickAdd == null),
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
