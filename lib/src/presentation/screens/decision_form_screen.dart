import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/decision.dart';
import '../../logic/choices.dart';
import '../../logic/day_part.dart';
import '../providers/decision_provider.dart';
import '../widgets/common.dart';
import '../widgets/entry_form.dart';

/// Adds a decision, or edits [existing].
class DecisionFormScreen extends ConsumerStatefulWidget {
  final Decision? existing;
  final String initialPrompt;

  const DecisionFormScreen({super.key, this.existing, this.initialPrompt = ''});

  @override
  ConsumerState<DecisionFormScreen> createState() => _DecisionFormScreenState();
}

class _DecisionFormScreenState extends ConsumerState<DecisionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(text: widget.existing?.title ?? widget.initialPrompt);
  late final _choiceControllers = [
    for (final choice in widget.existing?.choices ?? const ['']) TextEditingController(text: choice),
  ];
  late final _topics = {
    'Food',
    'Work',
    'Health',
    if (widget.existing?.category?.isNotEmpty ?? false) widget.existing!.category!,
  }.toList();
  late String? _topic = widget.existing?.category;
  late String? _timeOfDay = widget.existing?.timeOfDay;
  late bool _pickRandomly = widget.existing?.pickRandomly ?? false;
  late bool _isLocked = widget.existing?.isDefault ?? false;

  bool get _isNew => widget.existing == null;

  @override
  void dispose() {
    _titleController.dispose();
    for (final controller in _choiceControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The chosen time, or the one the title mentions if none was chosen.
  DayPart? get _dayPart =>
      _timeOfDay == null ? DayPart.mentionedIn(_titleController.text) : DayPart.values.asNameMap()[_timeOfDay];

  void _removeChoice(int index) {
    final controller = _choiceControllers.removeAt(index);
    setState(() {});
    // The field still uses it until this frame is drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  }

  Future<void> _save() async {
    final now = DateTime.now();
    final choices = distinctChoices(_choiceControllers.map((c) => c.text));
    final base = widget.existing ??
        Decision(
          id: const Uuid().v4(),
          userId: 'current_user',
          title: '',
          finalChoice: '',
          createdAt: now,
          lastUsedAt: now,
        );
    final decision = base.copyWith(
      title: _titleController.text.trim(),
      finalChoice: choices.first,
      otherChoices: choices.sublist(1),
      pickRandomly: _pickRandomly,
      category: _topic,
      timeOfDay: _timeOfDay,
      isDefault: _isLocked,
    );
    final decisions = ref.read(decisionsProvider.notifier);
    await (_isNew ? decisions.addDecision(decision) : decisions.updateDecision(decision));
    if (!mounted) return;
    showMessage(context, _isNew ? 'Decision saved' : 'Changes saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasSeveral = _choiceControllers.length > 1;
    return EntryForm(
      formKey: _formKey,
      title: _isNew ? 'New decision' : 'Edit decision',
      saveLabel: _isNew ? 'Save decision' : 'Save changes',
      accent: AppTheme.decision,
      onSave: _save,
      children: [
        LabeledField(
          label: 'When I need to decide…',
          hint: 'What to have for lunch on workdays',
          emptyError: 'Write what you need to decide',
          controller: _titleController,
          autofocus: _isNew && widget.initialPrompt.isEmpty,
          // The time below follows what is typed here.
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 24),
        LabeledField(
          label: hasSeveral ? '…choose one of these' : '…the answer is always',
          hint: 'Dal and rice',
          emptyError: 'Write the answer',
          controller: _choiceControllers.first,
          autofocus: _isNew && widget.initialPrompt.isNotEmpty,
          isAnswer: true,
        ),
        for (var i = 1; i < _choiceControllers.length; i++)
          Padding(
            key: ObjectKey(_choiceControllers[i]),
            padding: const EdgeInsets.only(top: 10),
            child: TextFormField(
              controller: _choiceControllers[i],
              autofocus: _choiceControllers[i].text.isEmpty,
              style: text.titleLarge,
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Answer ${i + 1}',
                suffixIcon: IconButton(
                  tooltip: 'Remove answer ${i + 1}',
                  icon: const Icon(Icons.close),
                  onPressed: () => _removeChoice(i),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _choiceControllers.add(TextEditingController())),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Add another answer'),
          ),
        ),
        if (hasSeveral) ...[
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Take turns')),
              ButtonSegment(value: true, label: Text('Surprise me')),
            ],
            selected: {_pickRandomly},
            onSelectionChanged: (value) => setState(() => _pickRandomly = value.first),
          ),
        ],
        const SizedBox(height: 24),
        LabelPicker(
          title: 'Time of day',
          options: [for (final part in DayPart.values) part.label],
          selected: {if (_dayPart != null) _dayPart!.label},
          onToggle: (label) => setState(() {
            _timeOfDay = _dayPart?.label == label ? DayPart.any : DayPart.values.firstWhere((p) => p.label == label).name;
          }),
        ),
        if (_dayPart != null) ...[
          const SizedBox(height: 8),
          Text('Shown first at this time of day', style: text.bodyMedium),
        ],
        const SizedBox(height: 24),
        LabelPicker(
          title: 'Topic',
          addLabel: 'New topic',
          options: _topics,
          selected: {if (_topic != null) _topic!},
          onToggle: (topic) => setState(() => _topic = _topic == topic ? null : topic),
          onAdd: (topic) => setState(() {
            if (!_topics.contains(topic)) _topics.add(topic);
            _topic = topic;
          }),
        ),
        const SizedBox(height: 24),
        LockSwitch(value: _isLocked, onChanged: (v) => setState(() => _isLocked = v)),
      ],
    );
  }
}
