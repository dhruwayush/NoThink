import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/decision.dart';
import '../providers/decision_provider.dart';
import '../widgets/common.dart';
import '../widgets/entry_form.dart';

class AddDecisionScreen extends ConsumerStatefulWidget {
  final String initialPrompt;
  const AddDecisionScreen({super.key, this.initialPrompt = ''});

  @override
  ConsumerState<AddDecisionScreen> createState() => _AddDecisionScreenState();
}

class _AddDecisionScreenState extends ConsumerState<AddDecisionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(text: widget.initialPrompt);
  final _choiceController = TextEditingController();
  final _topics = ['Food', 'Work', 'Health'];
  String? _topic;
  bool _isLocked = false;

  @override
  void dispose() {
    _titleController.dispose();
    _choiceController.dispose();
    super.dispose();
  }

  void _save() {
    final now = DateTime.now();
    ref.read(decisionsProvider.notifier).addDecision(Decision(
          id: const Uuid().v4(),
          userId: 'current_user',
          title: _titleController.text.trim(),
          finalChoice: _choiceController.text.trim(),
          category: _topic,
          isDefault: _isLocked,
          createdAt: now,
          lastUsedAt: now,
        ));
    showMessage(context, 'Decision saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return EntryForm(
      formKey: _formKey,
      title: 'New decision',
      saveLabel: 'Save decision',
      accent: AppTheme.decision,
      onSave: _save,
      children: [
        LabeledField(
          label: 'When I need to decide…',
          hint: 'What to have for lunch on workdays',
          emptyError: 'Write what you need to decide',
          controller: _titleController,
          autofocus: widget.initialPrompt.isEmpty,
        ),
        const SizedBox(height: 24),
        LabeledField(
          label: '…the answer is always',
          hint: 'Dal and rice',
          emptyError: 'Write the answer',
          controller: _choiceController,
          autofocus: widget.initialPrompt.isNotEmpty,
          isAnswer: true,
        ),
        const SizedBox(height: 32),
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
