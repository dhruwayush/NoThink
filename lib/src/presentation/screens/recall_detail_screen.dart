import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../../domain/models/decision.dart';
import '../models/saved_item.dart';
import '../providers/decision_provider.dart';
import '../providers/memory_provider.dart';
import '../widgets/answer_card.dart';
import '../widgets/common.dart';
import '../widgets/entry_form.dart';

class RecallDetailScreen extends ConsumerStatefulWidget {
  final Object item; // Decision or ContextMemory

  const RecallDetailScreen({super.key, required this.item});

  @override
  ConsumerState<RecallDetailScreen> createState() => _RecallDetailScreenState();
}

class _RecallDetailScreenState extends ConsumerState<RecallDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _promptController = TextEditingController();
  final _answerController = TextEditingController();
  bool _isLocked = false;
  bool _isEditing = false;

  late SavedItem _item = switch (widget.item) {
    final Decision d => SavedItem.decision(d),
    final item => SavedItem.memory(item as ContextMemory),
  };

  @override
  void dispose() {
    _promptController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  void _startEditing() {
    _promptController.text = _item.prompt;
    _answerController.text = _item.answer;
    _isLocked = _item.isLocked;
    setState(() => _isEditing = true);
  }

  Future<void> _update(SavedItem updated) async {
    if (updated.isDecision) {
      await ref.read(decisionsProvider.notifier).updateDecision(updated.decision!);
    } else {
      await ref.read(memoriesProvider.notifier).updateMemory(updated.memory!);
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    final prompt = _promptController.text.trim();
    final answer = _answerController.text.trim();
    final updated = _item.isDecision
        ? SavedItem.decision(_item.decision!.copyWith(title: prompt, finalChoice: answer, isDefault: _isLocked))
        : SavedItem.memory(_item.memory!.copyWith(entityName: prompt, memory: answer));
    await _update(updated);
    if (!mounted) return;
    setState(() {
      _item = updated;
      _isEditing = false;
    });
    showMessage(context, 'Changes saved');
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
      await ref.read(decisionsProvider.notifier).deleteDecision(_item.decision!.id);
    } else {
      await ref.read(memoriesProvider.notifier).deleteMemory(_item.memory!.id);
    }
    if (!mounted) return;
    showMessage(context, _item.isDecision ? 'Decision deleted' : 'Memory deleted');
    Navigator.of(context).pop();
  }

  Future<void> _use() async {
    final now = DateTime.now();
    await _update(_item.isDecision
        ? SavedItem.decision(_item.decision!.copyWith(lastUsedAt: now, reuseCount: _item.useCount + 1))
        : SavedItem.memory(_item.memory!.copyWith(lastTriggered: now)));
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
    return PopScope(
      // Back leaves editing first, then the screen.
      canPop: !_isEditing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _isEditing = false);
      },
      child: Scaffold(
        appBar: _isEditing
            ? AppBar(
                leading: IconButton(
                  tooltip: 'Cancel editing',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _isEditing = false),
                ),
                title: Text(_item.isDecision ? 'Edit decision' : 'Edit memory'),
                actions: [
                  TextButton(onPressed: _saveChanges, child: const Text('Save')),
                  const SizedBox(width: 8),
                ],
              )
            : AppBar(
                actions: [
                  IconButton(tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: _startEditing),
                  IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
                  const SizedBox(width: 8),
                ],
              ),
        body: SafeArea(child: ContentWidth(child: _isEditing ? _editor() : _reader(context))),
      ),
    );
  }

  Widget _editor() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          LabeledField(
            label: _item.isDecision ? 'When I need to decide…' : 'Who or what is it about?',
            emptyError: _item.isDecision ? 'Write what you need to decide' : 'Write who or what this is about',
            controller: _promptController,
          ),
          const SizedBox(height: 24),
          LabeledField(
            label: _item.isDecision ? '…the answer is always' : 'What should you remember?',
            emptyError: _item.isDecision ? 'Write the answer' : 'Write what to remember',
            controller: _answerController,
            isAnswer: true,
          ),
          if (_item.isDecision) ...[
            const SizedBox(height: 24),
            LockSwitch(value: _isLocked, onChanged: (v) => setState(() => _isLocked = v)),
          ],
        ],
      ),
    );
  }

  Widget _reader(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final date = DateFormat('d MMM yyyy');
    final facts = [
      if (_item.isLocked) 'Locked',
      if (_item.isDecision) _item.useCount == 0 ? 'Not used yet' : 'Used ${countOf(_item.useCount, 'time', 'times')}',
      // A new decision starts with its creation date as "last used".
      if (_item.lastUsedAt != null && (!_item.isDecision || _item.useCount > 0))
        'Last used ${date.format(_item.lastUsedAt!)}',
      'Saved ${date.format(_item.createdAt)}',
    ];

    return Column(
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
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
                  onPressed: _copy,
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy'),
                ),
              ),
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
    );
  }
}
