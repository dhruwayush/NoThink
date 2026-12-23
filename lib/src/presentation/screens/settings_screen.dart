import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../providers/decision_provider.dart';
import '../providers/device_providers.dart';
import '../providers/memory_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _copyAll(BuildContext context, WidgetRef ref) async {
    final decisions = await ref.read(decisionsProvider.future);
    final memories = await ref.read(memoriesProvider.future);
    await Clipboard.setData(ClipboardData(
      text: const JsonEncoder.withIndent('  ').convert({
        'decisions': [for (final d in decisions) d.toJson()],
        'memories': [for (final m in memories) m.toJson()],
      }),
    ));
    if (context.mounted) showMessage(context, 'Copied. Paste it somewhere safe.');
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
                  leading: const Icon(Icons.copy),
                  title: Text('Copy all data', style: text.titleMedium),
                  subtitle: Text('As JSON, to keep as a backup', style: text.bodyMedium),
                  onTap: () => _copyAll(context, ref),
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
