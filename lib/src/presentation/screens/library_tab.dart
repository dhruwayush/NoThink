import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../providers/saved_items_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';

enum _Filter { all, decisions, memories }

/// Everything saved, newest first.
class LibraryTab extends ConsumerStatefulWidget {
  const LibraryTab({super.key});

  @override
  ConsumerState<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends ConsumerState<LibraryTab> {
  _Filter _filter = _Filter.all;

  /// Heading for the day or month something was saved.
  static String _period(DateTime date, DateTime now) {
    final daysAgo = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(date.year, date.month, date.day))
        .inDays;
    if (daysAgo <= 0) return 'Today';
    if (daysAgo == 1) return 'Yesterday';
    if (daysAgo < 7) return 'Last 7 days';
    return DateFormat('MMMM yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          Text('Saved', style: text.headlineMedium),
          const SizedBox(height: 16),
          SegmentedButton<_Filter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Filter.all, label: Text('All')),
              ButtonSegment(value: _Filter.decisions, label: Text('Decisions')),
              ButtonSegment(value: _Filter.memories, label: Text('Memories')),
            ],
            selected: {_filter},
            onSelectionChanged: (selection) => setState(() => _filter = selection.single),
          ),
          Expanded(
            child: ref.watch(savedItemsProvider).when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const LoadError(),
                  data: (all) {
                    final items = switch (_filter) {
                      _Filter.all => all,
                      _Filter.decisions => all.where((i) => i.isDecision).toList(),
                      _Filter.memories => all.where((i) => !i.isDecision).toList(),
                    };
                    if (items.isEmpty) {
                      return ScreenMessage(
                        title: switch (_filter) {
                          _Filter.all => 'Nothing saved yet',
                          _Filter.decisions => 'No decisions yet',
                          _Filter.memories => 'No memories yet',
                        },
                        body: 'Whatever you save shows up here.',
                        action: const AddButtons(),
                      );
                    }
                    final now = DateTime.now();
                    return ListView.builder(
                      padding: const EdgeInsets.only(top: 8, bottom: 24),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final period = _period(item.createdAt, now);
                        final startsPeriod = index == 0 || _period(items[index - 1].createdAt, now) != period;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (startsPeriod)
                              Padding(
                                padding: const EdgeInsets.only(top: 16, bottom: 12),
                                child: Text(period, style: text.labelMedium),
                              ),
                            AnswerCard(item: item),
                            const SizedBox(height: 10),
                          ],
                        );
                      },
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }
}
