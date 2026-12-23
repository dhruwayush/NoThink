import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/android_bridge.dart';
import '../../data/services/backup_files.dart';
import '../../data/services/reminder_service.dart';
import '../../data/services/voice_input.dart';
import '../../domain/models/decision.dart';
import '../../logic/for_now.dart';
import 'decision_provider.dart';
import 'memory_provider.dart';
import 'settings_provider.dart';

final androidBridgeProvider = Provider<AndroidBridge>((ref) => AndroidBridge());
final reminderServiceProvider = Provider<ReminderService>((ref) => ReminderService());
final voiceInputProvider = Provider<VoiceInput>((ref) => VoiceInput());
final backupFilesProvider = Provider<BackupFiles>((ref) => BackupFiles());

/// Whether the app is in front of the user. Null means Android hasn't said yet
/// that it isn't.
bool get isAppShown =>
    (WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed) == AppLifecycleState.resumed;

/// Replaced in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The time the screens go by. Refreshed when the app comes back to the front.
final nowProvider = Provider.autoDispose<DateTime>((ref) => ref.watch(clockProvider)());

/// Decisions for this part of the day that haven't been used yet.
final forNowProvider = Provider.autoDispose<List<Decision>>((ref) {
  final decisions = ref.watch(decisionsProvider).valueOrNull ?? const [];
  return decisionsFor(ref.watch(nowProvider), decisions);
});

/// The decision to ask "did it work?" about, if any.
final feedbackProvider = Provider.autoDispose<Decision?>((ref) {
  final decisions = ref.watch(decisionsProvider).valueOrNull ?? const [];
  return awaitingFeedback(ref.watch(nowProvider), decisions);
});

/// Keeps the home screen widget up to date for as long as something watches it.
final widgetSyncProvider = Provider.autoDispose<void>((ref) {
  final decisions = ref.watch(decisionsProvider).valueOrNull;
  if (decisions != null) {
    ref.read(androidBridgeProvider).updateWidget(widgetJson(ref.watch(nowProvider), decisions)).ignore();
  }
});

/// Keeps scheduled notifications up to date for as long as something watches it.
final reminderSyncProvider = Provider.autoDispose<void>((ref) {
  final memories = ref.watch(memoriesProvider).valueOrNull;
  if (memories != null) ref.read(reminderServiceProvider).sync(memories).ignore();
});

/// Hides the app's contents from other places on the phone while it has a lock.
final screenPrivacyProvider = Provider.autoDispose<void>((ref) {
  final isPrivate = ref.watch(settingsProvider.select((s) => s.appLock));
  ref.read(androidBridgeProvider).setPrivate(isPrivate).ignore();
});

/// The widget's schedule in the form the Android side reads.
String widgetJson(DateTime now, List<Decision> decisions) => jsonEncode([
      for (final entry in widgetSchedule(now, decisions))
        {
          'from': entry.from.millisecondsSinceEpoch,
          'items': [
            for (final d in entry.decisions) {'id': d.id, 'prompt': d.title, 'answer': d.finalChoice},
          ],
        },
    ]);
