import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../../logic/reminders.dart';
import '../providers/device_providers.dart';
import '../providers/memory_provider.dart';
import '../widgets/common.dart';
import '../widgets/entry_form.dart';
import '../widgets/reminder_field.dart';

/// Adds a memory, or edits [existing].
class MemoryFormScreen extends ConsumerStatefulWidget {
  final ContextMemory? existing;
  final String initialPrompt;
  final String initialMemory;

  const MemoryFormScreen({super.key, this.existing, this.initialPrompt = '', this.initialMemory = ''});

  @override
  ConsumerState<MemoryFormScreen> createState() => _MemoryFormScreenState();
}

class _MemoryFormScreenState extends ConsumerState<MemoryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.existing?.entityName ?? widget.initialPrompt);
  late final _memoryController = TextEditingController(text: widget.existing?.memory ?? widget.initialMemory);
  late final _tags = {...?widget.existing?.tags};
  late final _tagOptions = {'Home', 'Work', 'People', ..._tags}.toList();
  late Reminder? _reminder = Reminder.of(widget.existing);

  bool get _isNew => widget.existing == null;

  @override
  void dispose() {
    _nameController.dispose();
    _memoryController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final base = widget.existing ??
        ContextMemory(
          id: const Uuid().v4(),
          userId: 'current_user',
          entityType: 'person', // Not asked for or shown anywhere yet
          entityName: '',
          memory: '',
          createdAt: DateTime.now(),
        );
    final hadReminder = Reminder.of(widget.existing) != null;
    final memory = Reminder.apply(
      _reminder,
      base.copyWith(
        entityName: _nameController.text.trim(),
        memory: _memoryController.text.trim(),
        tags: _tags.toList(),
      ),
      ref.read(clockProvider)(),
    );
    final memories = ref.read(memoriesProvider.notifier);
    final reminders = ref.read(reminderServiceProvider);
    await (_isNew ? memories.addMemory(memory) : memories.updateMemory(memory));
    final canRemind =
        _reminder == null || hadReminder || await reminders.requestPermission();
    if (!mounted) return;
    showMessage(
      context,
      !canRemind ? remindersBlockedMessage : (_isNew ? 'Memory saved' : 'Changes saved'),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final hasPrompt = widget.initialPrompt.isNotEmpty;
    return EntryForm(
      formKey: _formKey,
      title: _isNew ? 'New memory' : 'Edit memory',
      saveLabel: _isNew ? 'Save memory' : 'Save changes',
      accent: AppTheme.memory,
      onSave: _save,
      children: [
        LabeledField(
          label: 'Who or what is it about?',
          hint: 'Building gate',
          emptyError: 'Write who or what this is about',
          controller: _nameController,
          autofocus: _isNew && !hasPrompt,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 24),
        LabeledField(
          label: 'What should you remember?',
          hint: 'Code is 4821, then press #',
          emptyError: 'Write what to remember',
          controller: _memoryController,
          autofocus: _isNew && hasPrompt && widget.initialMemory.isEmpty,
          isAnswer: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        ReminderField(
          value: _reminder,
          // A date in the text is offered as the date to be reminded about.
          suggestion: findDate('${_nameController.text} ${_memoryController.text}', ref.read(clockProvider)()),
          onChanged: (reminder) => setState(() => _reminder = reminder),
        ),
        const SizedBox(height: 24),
        LabelPicker(
          title: 'Tags',
          addLabel: 'New tag',
          options: _tagOptions,
          selected: _tags,
          onToggle: (tag) => setState(() => _tags.contains(tag) ? _tags.remove(tag) : _tags.add(tag)),
          onAdd: (tag) => setState(() {
            if (!_tagOptions.contains(tag)) _tagOptions.add(tag);
            _tags.add(tag);
          }),
        ),
      ],
    );
  }
}
