import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../../domain/models/decision.dart';
import '../../logic/choices.dart';
import '../../logic/day_part.dart';
import '../models/saved_item.dart';
import '../providers/decision_provider.dart';
import '../providers/device_providers.dart';
import '../providers/memory_provider.dart';
import '../providers/saved_items_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';
import '../widgets/reminder_field.dart';
import 'decision_form_screen.dart';
import 'memory_form_screen.dart';

class RecallDetailScreen extends ConsumerStatefulWidget {
  final Object item; // Decision or ContextMemory

  const RecallDetailScreen({super.key, required this.item});

  @override
  ConsumerState<RecallDetailScreen> createState() => _RecallDetailScreenState();
}

class _RecallDetailScreenState extends ConsumerState<RecallDetailScreen> {
  late SavedItem _item = switch (widget.item) {
    final Decision d => SavedItem.decision(d),
    final item => SavedItem.memory(item as ContextMemory),
  };

  void _edit() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _item.isDecision
          ? DecisionFormScreen(existing: _item.decision)
          : MemoryFormScreen(existing: _item.memory),
    ));
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_item.isDecision ? 'Delete this decision?' : 'Delete this memory?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (_item.isDecision) {
      await ref.read(decisionsProvider.notifier).deleteDecision(_item.id);
    } else {
      await ref.read(memoriesProvider.notifier).deleteMemory(_item.id);
    }
    if (!mounted) return;
    showMessage(context, _item.isDecision ? 'Decision deleted' : 'Memory deleted');
    Navigator.of(context).pop();
  }

  Future<void> _use() async {
    final now = ref.read(clockProvider)();
    if (_item.isDecision) {
      await ref.read(decisionsProvider.notifier).updateDecision(_item.decision!.used(now));
    } else {
      await ref.read(memoriesProvider.notifier).updateMemory(_item.memory!.copyWith(lastTriggered: now));
    }
    if (!mounted) return;
    showMessage(context, _item.isDecision ? 'Done. One less thing to decide.' : 'Marked as used');
    Navigator.of(context).pop();
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _item.answer));
    if (mounted) showMessage(context, 'Copied');
  }

  @override
  Widget build(BuildContext context) {
    // Follows changes made elsewhere. Keeps the last version once it's deleted.
    final items = ref.watch(savedItemsProvider).valueOrNull ?? const [];
    _item = items.where((i) => i.id == _item.id && i.isDecision == _item.isDecision).firstOrNull ?? _item;

    final text = Theme.of(context).textTheme;
    final date = DateFormat('d MMM yyyy');
    final reminder = Reminder.of(_item.memory);
    final dayPart = _item.decision?.dayPart;
    final facts = [
      if (reminder != null) 'Reminder: ${reminder.summary}',
      if (dayPart != null) 'Time of day: ${dayPart.label}',
      if (_item.isLocked) 'Locked',
      if (_item.isDecision) _item.useCount == 0 ? 'Not used yet' : 'Used ${countOf(_item.useCount, 'time', 'times')}',
      // A new decision starts with its creation date as "last used".
      if (_item.lastUsedAt != null && (!_item.isDecision || _item.useCount > 0))
        'Last used ${date.format(_item.lastUsedAt!)}',
      'Saved ${date.format(_item.createdAt)}',
    ];

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: _edit),
          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: KindIcon(isDecision: _item.isDecision, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_item.prompt, style: text.bodyLarge!.copyWith(color: AppTheme.textMuted)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SelectionArea(
                      child: Text(
                        _item.answer,
                        // Long notes stay readable at a smaller size.
                        style: _item.answer.length <= 80 ? text.displaySmall : text.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
                          onPressed: _copy,
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Copy'),
                        ),
                        if (_item.choiceCount > 1)
                          TextButton.icon(
                            onPressed: () => ref
                                .read(decisionsProvider.notifier)
                                .updateDecision(_item.decision!.withNextChoice()),
                            icon: Icon(_item.decision!.pickRandomly ? Icons.shuffle : Icons.skip_next, size: 20),
                            label: const Text('Something else'),
                          ),
                      ],
                    ),
                    if (_item.choiceCount > 1) ...[
                      const SizedBox(height: 16),
                      Text(
                        _item.decision!.pickRandomly ? 'Also in the mix' : 'Up next',
                        style: text.labelMedium,
                      ),
                      const SizedBox(height: 8),
                      for (final choice in _item.decision!.otherChoices)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(choice, style: text.bodyLarge),
                        ),
                    ],
                    if (_item.tags.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Wrap(spacing: 8, runSpacing: 8, children: [for (final tag in _item.tags) Chip(label: Text(tag))]),
                    ],
                    const SizedBox(height: 28),
                    for (final fact in facts)
                      Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(fact, style: text.bodyMedium)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _item.isDecision ? AppTheme.decision : AppTheme.memory,
                  ),
                  onPressed: _use,
                  child: const Text('Use this'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
