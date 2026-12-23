import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/device_auth.dart';
import '../../logic/backup.dart';
import '../models/saved_item.dart';
import '../providers/decision_provider.dart';
import '../providers/device_providers.dart';
import '../providers/lock_provider.dart';
import '../providers/memory_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _setLock(BuildContext context, WidgetRef ref, bool enabled) async {
    final result = await ref.read(lockProvider.notifier).setEnabled(enabled);
    if (!context.mounted) return;
    switch (result) {
      case AuthResult.confirmed:
        showMessage(context, enabled ? 'Lock turned on' : 'Lock turned off');
      case AuthResult.failed:
        showMessage(context, "Couldn't confirm it's you. Nothing changed.");
      case AuthResult.notSetUp:
        showMessage(context, "Set up a fingerprint or PIN in your phone's settings first.");
    }
  }

  Future<void> _backUp(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Back up everything?'),
        content: const Text(
          'Anyone who opens the file can read it, including saved codes and passwords. Keep it somewhere private.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Choose where')),
        ],
      ),
    );
    if (confirmed != true) return;
    final now = ref.read(clockProvider)();
    final backup = Backup(
      decisions: await ref.read(decisionsProvider.future),
      memories: await ref.read(memoriesProvider.future),
      createdAt: now,
    );
    try {
      final saved = await ref.read(backupFilesProvider).save(
            'nothink-backup-${DateFormat('yyyy-MM-dd').format(now)}.json',
            utf8.encode(backup.encode()),
          );
      if (!saved) return;
      ref.read(settingsProvider.notifier).setLastBackup(now);
      if (context.mounted) showMessage(context, 'Backup saved');
    } on Exception {
      if (context.mounted) showMessage(context, "The backup wasn't saved. Try a different folder.");
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final Backup backup;
    try {
      final bytes = await ref.read(backupFilesProvider).open();
      if (bytes == null) return;
      backup = Backup.decode(bytes);
    } on BackupException catch (e) {
      if (context.mounted) showMessage(context, e.message);
      return;
    } on Exception {
      if (context.mounted) showMessage(context, "That file couldn't be opened.");
      return;
    }

    final missing = backup.without(
      await ref.read(decisionsProvider.future),
      await ref.read(memoriesProvider.future),
    );
    if (!context.mounted) return;
    if (missing.itemCount == 0) {
      return showMessage(context, 'Nothing to restore. Everything in this backup is already here.');
    }

    final date = backup.createdAt == null ? '' : ' from ${DateFormat('d MMM yyyy').format(backup.createdAt!)}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: Text(
          'Adds ${countOf(missing.decisions.length, 'decision', 'decisions')} and '
          '${countOf(missing.memories.length, 'memory', 'memories')}$date. '
          'What you already have stays as it is.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Restore')),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(decisionsProvider.notifier).addAll(missing.decisions);
    await ref.read(memoriesProvider.notifier).addAll(missing.memories);
    // A new phone hasn't been asked to allow notifications yet.
    final canRemind = !missing.memories.any((m) => m.remindOn != null) ||
        await ref.read(reminderServiceProvider).requestPermission();
    if (!context.mounted) return;
    showMessage(
      context,
      canRemind
          ? 'Restored ${countOf(missing.itemCount, 'item', 'items')}'
          : "Restored, but you won't be reminded. Allow notifications for NoThink in your phone's settings.",
    );
  }

  Future<void> _addWidget(BuildContext context, WidgetRef ref) async {
    final offered = await ref.read(androidBridgeProvider).requestAddWidget();
    if (!offered && context.mounted) {
      showMessage(context, 'Touch and hold your home screen, tap Widgets, then find NoThink.');
    }
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text('All decisions and memories on this device will be deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(decisionsProvider.notifier).clearAll();
    await ref.read(memoriesProvider.notifier).clearAll();
    if (context.mounted) showMessage(context, 'Everything deleted');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ContentWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              if (ref.watch(deviceAuthProvider).isSupported) ...[
                _Section(title: 'Privacy', children: [
                  SwitchListTile(
                    title: Text('Lock NoThink', style: text.titleMedium),
                    subtitle: Text(
                      'Open with your fingerprint, face or phone PIN. Locks after 30 seconds away.',
                      style: text.bodyMedium,
                    ),
                    value: settings.appLock,
                    onChanged: (enabled) => _setLock(context, ref, enabled),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'The lock also blocks screenshots. The home screen widget and reminders still show without it.',
                      style: text.bodyMedium,
                    ),
                  ),
                ]),
                const SizedBox(height: 28),
              ],
              _Section(title: 'AI', children: [
                SwitchListTile(
                  title: Text('AI suggestions', style: text.titleMedium),
                  subtitle: Text("Suggest an answer when you're making a decision", style: text.bodyMedium),
                  value: settings.aiProcessingMode,
                  onChanged: ref.read(settingsProvider.notifier).toggleAiMode,
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'When on, decision searches send your search text, your 10 most recently used decisions '
                    'and all saved memories to OpenRouter. Other searches may send the search text only. '
                    'When off, NoThink sends nothing.',
                    style: text.bodyMedium,
                  ),
                ),
              ]),
              const SizedBox(height: 28),
              if (ref.watch(androidBridgeProvider).isSupported) ...[
                _Section(title: 'Home screen', children: [
                  ListTile(
                    leading: const Icon(Icons.widgets_outlined),
                    title: Text('Add the widget', style: text.titleMedium),
                    subtitle: Text(
                      'Search, and the decisions for this time of day. Memories are never shown on it.',
                      style: text.bodyMedium,
                    ),
                    onTap: () => _addWidget(context, ref),
                  ),
                ]),
                const SizedBox(height: 28),
              ],
              _Section(title: 'Voice', children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    "Tap the microphone to search or save by speaking. Your phone's speech service turns it into text, "
                    'and may send the recording to Google or Apple to do so.',
                    style: text.bodyMedium,
                  ),
                ),
              ]),
              const SizedBox(height: 28),
              _Section(title: 'Your data', children: [
                ListTile(
                  leading: const Icon(Icons.phone_android),
                  title: Text('Saved on this device only', style: text.titleMedium),
                  subtitle: Text("Cloud sync isn't available yet", style: text.bodyMedium),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.save_alt),
                  title: Text('Back up', style: text.titleMedium),
                  subtitle: Text(
                    settings.lastBackup == null
                        ? 'Not backed up yet'
                        : 'Last backed up ${DateFormat('d MMM yyyy').format(settings.lastBackup!)}',
                    style: text.bodyMedium,
                  ),
                  onTap: () => _backUp(context, ref),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.settings_backup_restore),
                  title: Text('Restore', style: text.titleMedium),
                  subtitle: Text('Adds what is missing from a backup file', style: text.bodyMedium),
                  onTap: () => _restore(context, ref),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  title: Text('Delete everything', style: text.titleMedium!.copyWith(color: AppTheme.danger)),
                  onTap: () => _deleteAll(context, ref),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 10),
          Material(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radius),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ],
      );
}
