import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/context_memory.dart';
import '../../logic/reminders.dart';
import '../providers/device_providers.dart';

const remindersBlockedMessage = "Saved, but you won't be reminded. Allow notifications for NoThink in your phone's settings.";

/// When to be reminded about a memory.
class Reminder {
  final DateTime on;
  final bool yearly;
  final int daysBefore;

  const Reminder(this.on, {this.yearly = false, this.daysBefore = 1});

  Reminder.at(FoundDate found) : this(found.date, yearly: found.yearly);

  static Reminder? of(ContextMemory? memory) => memory?.remindOn == null
      ? null
      : Reminder(memory!.remindOn!, yearly: memory.remindYearly, daysBefore: memory.remindDaysBefore);

  /// [memory] with this reminder, or with none.
  static ContextMemory apply(Reminder? reminder, ContextMemory memory, DateTime now) => memory.copyWith(
        remindOn: reminder?.on,
        remindYearly: reminder?.yearly ?? false,
        remindDaysBefore: reminder?.daysBefore ?? 1,
        remindSetAt: reminder == of(memory) ? memory.remindSetAt : now,
      );

  @override
  bool operator ==(Object other) =>
      other is Reminder && other.on == on && other.yearly == yearly && other.daysBefore == daysBefore;

  @override
  int get hashCode => Object.hash(on, yearly, daysBefore);

  /// "The day before 4 March, every year".
  String get summary => [
        _noticeLabels[daysBefore] ?? '$daysBefore days before',
        if (daysBefore == 0) '·',
        yearly ? '${DateFormat('d MMMM').format(on)}, every year' : DateFormat('d MMMM yyyy').format(on),
      ].join(' ');
}

const _noticeLabels = {0: 'On the day', 1: 'The day before', 7: 'A week before'};

/// Turns a reminder on and sets its date.
class ReminderField extends ConsumerWidget {
  final Reminder? value;
  final FoundDate? suggestion;
  final ValueChanged<Reminder?> onChanged;

  const ReminderField({super.key, required this.value, required this.suggestion, required this.onChanged});

  Future<void> _pickDate(BuildContext context, WidgetRef ref) async {
    final now = ref.read(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final current = value?.on ?? today;
    final picked = await showDatePicker(
      context: context,
      // Yearly dates may have been saved in an earlier year.
      firstDate: current.isBefore(today) ? current : today,
      lastDate: DateTime(now.year + 20),
      initialDate: current,
    );
    if (picked == null) return;
    onChanged(Reminder(picked, yearly: value?.yearly ?? false, daysBefore: value?.daysBefore ?? 1));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final reminder = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Remind me', style: text.titleMedium),
          subtitle: Text(
            reminder != null
                ? 'At about 9 in the morning'
                : suggestion != null
                    ? 'About ${DateFormat('d MMMM').format(suggestion!.date)}'
                    : 'About a date, like a birthday',
            style: text.bodyMedium,
          ),
          value: reminder != null,
          onChanged: (on) {
            if (!on) return onChanged(null);
            if (suggestion != null) return onChanged(Reminder.at(suggestion!));
            _pickDate(context, ref);
          },
        ),
        if (reminder != null) ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ActionChip(
                avatar: const Icon(Icons.event, size: 18, color: AppTheme.memory),
                label: Text(DateFormat(reminder.yearly ? 'd MMMM' : 'd MMMM yyyy').format(reminder.on)),
                tooltip: 'Change date',
                onPressed: () => _pickDate(context, ref),
              ),
              FilterChip(
                label: const Text('Every year'),
                selected: reminder.yearly,
                onSelected: (yearly) =>
                    onChanged(Reminder(reminder.on, yearly: yearly, daysBefore: reminder.daysBefore)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final MapEntry(key: days, value: label) in _noticeLabels.entries)
                ChoiceChip(
                  label: Text(label),
                  selected: reminder.daysBefore == days,
                  onSelected: (_) => onChanged(Reminder(reminder.on, yearly: reminder.yearly, daysBefore: days)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
