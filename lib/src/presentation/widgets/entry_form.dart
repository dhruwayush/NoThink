import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import 'common.dart';

/// Layout shared by the screens that add something: fields above a save button
/// that stays visible over the keyboard.
class EntryForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String title;
  final String saveLabel;
  final Color accent;
  final VoidCallback onSave;
  final List<Widget> children;

  const EntryForm({
    super.key,
    required this.formKey,
    required this.title,
    required this.saveLabel,
    required this.accent,
    required this.onSave,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const CloseButton(), title: Text(title)),
      body: SafeArea(
        child: ContentWidth(
          child: Form(
            key: formKey,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed: () {
                        if (formKey.currentState!.validate()) onSave();
                      },
                      child: Text(saveLabel),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A required text field with its label above it.
class LabeledField extends StatelessWidget {
  final String label;
  final String hint;
  final String emptyError;
  final TextEditingController controller;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  /// Uses the large type that answers are shown in.
  final bool isAnswer;

  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    required this.emptyError,
    this.hint = '',
    this.autofocus = false,
    this.onChanged,
    this.isAnswer = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final style = isAnswer ? text.titleLarge! : text.bodyLarge!;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: text.titleMedium),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            autofocus: autofocus,
            onChanged: onChanged,
            style: style,
            minLines: 1,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: hint, hintStyle: style.copyWith(color: AppTheme.textMuted)),
            validator: (value) => (value ?? '').trim().isEmpty ? emptyError : null,
          ),
        ],
      ),
    );
  }
}

/// Selectable labels, plus a way to add a new one if [onAdd] is given.
class LabelPicker extends StatelessWidget {
  final String title;
  final String addLabel;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<String>? onAdd;

  const LabelPicker({
    super.key,
    required this.title,
    this.addLabel = '',
    required this.options,
    required this.selected,
    required this.onToggle,
    this.onAdd,
  });

  Future<void> _add(BuildContext context) async {
    var value = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(addLabel),
        content: TextField(
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (v) => value = v,
          onSubmitted: (v) => Navigator.pop(context, v),
          decoration: const InputDecoration(hintText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, value), child: const Text('Add')),
        ],
      ),
    );
    final name = result?.trim() ?? '';
    if (name.isEmpty) return;
    // Reuse an existing label if only its capitals differ.
    onAdd!(options.firstWhere((o) => o.toLowerCase() == name.toLowerCase(), orElse: () => name));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(TextSpan(
          text: title,
          style: text.titleMedium,
          children: [TextSpan(text: '  Optional', style: text.bodyMedium)],
        )),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in options)
              FilterChip(
                label: Text(option),
                selected: selected.contains(option),
                onSelected: (_) => onToggle(option),
              ),
            if (onAdd != null)
              ActionChip(
                avatar: const Icon(Icons.add, size: 18, color: AppTheme.textMuted),
                label: Text(addLabel),
                onPressed: () => _add(context),
              ),
          ],
        ),
      ],
    );
  }
}

/// The lock switch, worded the same wherever it appears.
class LockSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const LockSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Lock this decision', style: text.titleMedium),
      subtitle: Text('Rank it higher when it matches a search', style: text.bodyMedium),
      value: value,
      onChanged: onChanged,
    );
  }
}
