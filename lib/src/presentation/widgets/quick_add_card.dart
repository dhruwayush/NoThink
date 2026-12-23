import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../../domain/models/decision.dart';
import '../../logic/choices.dart';
import '../../logic/quick_add.dart';
import '../../logic/reminders.dart';
import '../providers/decision_provider.dart';
import '../providers/device_providers.dart';
import '../providers/memory_provider.dart';
import 'answer_card.dart';
import 'common.dart';
import 'reminder_field.dart';

/// Shows how a typed or spoken line will be saved, and saves it.
class QuickAddCard extends ConsumerStatefulWidget {
  final QuickAdd entry;
  final VoidCallback onSaved;

  const QuickAddCard({super.key, required this.entry, required this.onSaved});

  @override
  ConsumerState<QuickAddCard> createState() => QuickAddCardState();
}

class QuickAddCardState extends ConsumerState<QuickAddCard> {
  // Null until the user overrides the guess.
  bool? _isDecisionChoice;
  bool? _remindChoice;

  QuickAdd get _entry => widget.entry;
  bool get _isDecision => _isDecisionChoice ?? _entry.looksLikeDecision;

  FoundDate? get _date =>
      _isDecision ? null : findDate('${_entry.prompt} ${_entry.answer}', ref.read(clockProvider)());
  bool get _remind => _date != null && (_remindChoice ?? _date!.isEvent);

  bool _isSamePrompt(String other) => other.trim().toLowerCase() == _entry.prompt.toLowerCase();

  Decision? get _sameDecision => _isDecision
      ? ref.read(decisionsProvider).valueOrNull?.where((d) => _isSamePrompt(d.title)).firstOrNull
      : null;

  ContextMemory? get _sameMemory => _isDecision
      ? null
      : ref.read(memoriesProvider).valueOrNull?.where((m) => _isSamePrompt(m.entityName)).firstOrNull;

  /// Saves from the keyboard, unless that would replace something.
  void submit() {
    if (_sameMemory == null) _save();
  }

  Future<void> _save() async {
    // This card is gone once it has saved, but the navigator stays.
    final navigator = Navigator.of(context);
    final reminders = ref.read(reminderServiceProvider);
    final needsPermission = _remind;
    await (_isDecision ? _saveDecision() : _saveMemory());
    widget.onSaved();
    final canRemind = !needsPermission || await reminders.requestPermission();
    if (navigator.mounted) showMessage(navigator.context, canRemind ? 'Saved' : remindersBlockedMessage);
  }

  Future<void> _saveDecision() {
    final decisions = ref.read(decisionsProvider.notifier);
    final existing = _sameDecision;
    if (existing != null) {
      final choices = distinctChoices([...existing.choices, ..._entry.choices]);
      return decisions.updateDecision(existing.copyWith(otherChoices: choices.sublist(1)));
    }
    final now = DateTime.now();
    return decisions.addDecision(Decision(
      id: const Uuid().v4(),
      userId: 'current_user',
      title: _entry.prompt,
      finalChoice: _entry.choices.first,
      otherChoices: _entry.choices.sublist(1),
      createdAt: now,
      lastUsedAt: now,
    ));
  }

  Future<void> _saveMemory() {
    final memories = ref.read(memoriesProvider.notifier);
    final existing = _sameMemory;
    final base = existing ??
        ContextMemory(
          id: const Uuid().v4(),
          userId: 'current_user',
          entityType: 'person', // Not asked for or shown anywhere yet
          entityName: _entry.prompt,
          memory: '',
          createdAt: DateTime.now(),
        );
    final memory = Reminder.apply(
      _remind ? Reminder.at(_date!) : Reminder.of(existing),
      base.copyWith(memory: _entry.answer),
      ref.read(clockProvider)(),
    );
    return existing == null ? memories.addMemory(memory) : memories.updateMemory(memory);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(decisionsProvider);
    ref.watch(memoriesProvider);
    final text = Theme.of(context).textTheme;
    final accent = _isDecision ? AppTheme.decision : AppTheme.memory;
    final date = _date;
    final sameDecision = _sameDecision;
    final sameMemory = _sameMemory;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KindIcon(isDecision: _isDecision),
              const SizedBox(width: 10),
              Expanded(child: Text(_entry.prompt, style: text.bodyMedium)),
            ],
          ),
          const SizedBox(height: 10),
          for (final answer in _isDecision ? _entry.choices : [_entry.answer]) Text(answer, style: text.titleLarge),
          if (sameDecision != null) ...[
            const SizedBox(height: 10),
            Text('You already have: ${sameDecision.choices.join(', ')}', style: text.bodyMedium),
          ],
          if (sameMemory != null) ...[
            const SizedBox(height: 10),
            Text('This replaces: ${sameMemory.memory}', style: text.bodyMedium),
          ],
          const SizedBox(height: 16),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Decision')),
              ButtonSegment(value: false, label: Text('Memory')),
            ],
            selected: {_isDecision},
            onSelectionChanged: (value) => setState(() => _isDecisionChoice = value.first),
          ),
          if (date != null)
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.only(top: 8),
                title: Text('Remind me', style: text.titleMedium),
                subtitle: Text(Reminder.at(date).summary, style: text.bodyMedium),
                value: _remind,
                onChanged: (value) => setState(() => _remindChoice = value),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: _save,
            child: Text(sameDecision != null
                ? 'Add as another answer'
                : sameMemory != null
                    ? 'Replace'
                    : 'Save'),
          ),
        ],
      ),
    );
  }
}
