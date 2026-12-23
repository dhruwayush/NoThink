import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../providers/memory_provider.dart';
import '../widgets/common.dart';
import '../widgets/entry_form.dart';

class AddMemoryScreen extends ConsumerStatefulWidget {
  final String initialPrompt;
  const AddMemoryScreen({super.key, this.initialPrompt = ''});

  @override
  ConsumerState<AddMemoryScreen> createState() => _AddMemoryScreenState();
}

class _AddMemoryScreenState extends ConsumerState<AddMemoryScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.initialPrompt);
  final _memoryController = TextEditingController();
  final _tagOptions = ['Home', 'Work', 'People'];
  final _tags = <String>{};

  @override
  void dispose() {
    _nameController.dispose();
    _memoryController.dispose();
    super.dispose();
  }

  void _save() {
    ref.read(memoriesProvider.notifier).addMemory(ContextMemory(
          id: const Uuid().v4(),
          userId: 'current_user',
          entityType: 'person', // Not asked for or shown anywhere yet
          entityName: _nameController.text.trim(),
          memory: _memoryController.text.trim(),
          tags: _tags.toList(),
          createdAt: DateTime.now(),
        ));
    showMessage(context, 'Memory saved');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return EntryForm(
      formKey: _formKey,
      title: 'New memory',
      saveLabel: 'Save memory',
      accent: AppTheme.memory,
      onSave: _save,
      children: [
        LabeledField(
          label: 'Who or what is it about?',
          hint: 'Building gate',
          emptyError: 'Write who or what this is about',
          controller: _nameController,
          autofocus: widget.initialPrompt.isEmpty,
        ),
        const SizedBox(height: 24),
        LabeledField(
          label: 'What should you remember?',
          hint: 'Code is 4821, then press #',
          emptyError: 'Write what to remember',
          controller: _memoryController,
          autofocus: widget.initialPrompt.isNotEmpty,
          isAnswer: true,
        ),
        const SizedBox(height: 32),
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
