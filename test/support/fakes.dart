import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:nothink/src/data/services/android_bridge.dart';
import 'package:nothink/src/data/services/backup_files.dart';
import 'package:nothink/src/data/services/device_auth.dart';
import 'package:nothink/src/data/services/open_router_service.dart';
import 'package:nothink/src/data/services/reminder_service.dart';
import 'package:nothink/src/data/services/voice_input.dart';
import 'package:nothink/src/domain/models/context_memory.dart';
import 'package:nothink/src/domain/models/decision.dart';
import 'package:nothink/src/domain/repositories/i_context_memory_repository.dart';
import 'package:nothink/src/domain/repositories/i_decision_repository.dart';

final _date = DateTime(2025);

Decision decision(
  String title, {
  String choice = 'x',
  String? category,
  bool locked = false,
  int reuseCount = 0,
  DateTime? lastUsedAt,
  List<String> others = const [],
  String? timeOfDay,
  double score = 0,
}) =>
    Decision(
      id: title,
      userId: 'u',
      title: title,
      finalChoice: choice,
      otherChoices: others,
      timeOfDay: timeOfDay,
      successScore: score,
      category: category,
      isDefault: locked,
      reuseCount: reuseCount,
      createdAt: _date,
      lastUsedAt: lastUsedAt ?? _date,
    );

ContextMemory memory(
  String name,
  String text, {
  List<String> tags = const [],
  DateTime? remindOn,
  bool yearly = false,
  int daysBefore = 1,
  DateTime? remindSetAt,
}) =>
    ContextMemory(
      id: name,
      userId: 'u',
      entityType: 'thing',
      entityName: name,
      memory: text,
      tags: tags,
      remindOn: remindOn,
      remindYearly: yearly,
      remindDaysBefore: daysBefore,
      remindSetAt: remindSetAt,
      createdAt: _date,
    );

class FakeDecisionRepository implements IDecisionRepository {
  final Map<String, Decision> items;
  FakeDecisionRepository([List<Decision> initial = const []]) : items = {for (final d in initial) d.id: d};

  @override
  Future<List<Decision>> getAllDecisions() async => items.values.toList();
  @override
  Future<void> saveDecision(Decision decision) async => items[decision.id] = decision;
  @override
  Future<void> updateDecision(Decision decision) async => items[decision.id] = decision;
  @override
  Future<void> deleteDecision(String id) async => items.remove(id);
  @override
  Future<void> deleteAll() async => items.clear();
  @override
  Future<void> syncWithRemote() async {}
}

class FakeMemoryRepository implements IContextMemoryRepository {
  final Map<String, ContextMemory> items;
  FakeMemoryRepository([List<ContextMemory> initial = const []]) : items = {for (final m in initial) m.id: m};

  @override
  Future<List<ContextMemory>> getAllMemories() async => items.values.toList();
  @override
  Future<void> saveMemory(ContextMemory memory) async => items[memory.id] = memory;
  @override
  Future<void> updateMemory(ContextMemory memory) async => items[memory.id] = memory;
  @override
  Future<void> deleteMemory(String id) async => items.remove(id);
  @override
  Future<void> deleteAll() async => items.clear();
  @override
  Future<void> syncWithRemote() async {}
}

/// Records what would have been sent to the AI.
class FakeAiService implements OpenRouterService {
  final String? intent;
  FakeAiService({this.intent});

  final classified = <String>[];
  final recommended = <String>[];
  List<Map<String, dynamic>> lastHistory = [];

  int get callCount => classified.length + recommended.length;

  @override
  Future<String?> classifyIntent(String query) async {
    classified.add(query);
    return intent;
  }

  @override
  Future<String?> getDecisionRecommendation(
    String query,
    List<Map<String, dynamic>> history,
    List<Map<String, dynamic>> memories,
  ) async {
    recommended.add(query);
    lastHistory = history;
    return 'AI: $query';
  }
}

class FakeAndroidBridge implements AndroidBridge {
  LaunchAction? waiting;
  VoidCallback? _onWaiting;
  String? widgetJson;

  /// As if the app was opened again, for example from a share menu.
  void send(LaunchAction action) {
    waiting = action;
    _onWaiting!();
  }

  @override
  bool get isSupported => true;
  @override
  void listen(VoidCallback onWaiting) => _onWaiting = onWaiting;
  @override
  Future<LaunchAction?> takeLaunchAction() async {
    final action = waiting;
    waiting = null;
    return action;
  }

  @override
  Future<void> updateWidget(String json) async => widgetJson = json;
  @override
  Future<bool> requestAddWidget() async => false;

  bool? isPrivate;
  @override
  Future<void> setPrivate(bool isPrivate) async => this.isPrivate = isPrivate;
}

class FakeDeviceAuth implements DeviceAuth {
  AuthResult result = AuthResult.confirmed;
  int asked = 0;

  /// Set to keep the prompt open until it completes.
  Completer<void>? prompt;

  @override
  bool get isSupported => true;
  @override
  Future<AuthResult> confirm(String reason) async {
    asked++;
    await prompt?.future;
    return result;
  }
}

class FakeBackupFiles implements BackupFiles {
  Uint8List? file;
  String? name;
  bool cancel = false;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    if (cancel) return false;
    this.name = name;
    file = bytes;
    return true;
  }

  @override
  Future<Uint8List?> open() async => cancel ? null : file;
}

class FakeReminderService implements ReminderService {
  bool allowed = true;
  int permissionRequests = 0;
  List<ContextMemory> synced = [];
  void Function(String memoryId)? onOpened;

  @override
  bool get isSupported => true;
  @override
  Future<void> listen(void Function(String memoryId) onOpened) async => this.onOpened = onOpened;
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allowed;
  }

  @override
  Future<void> sync(List<ContextMemory> memories) async => synced = memories;
}

class FakeVoiceInput implements VoiceInput {
  bool available = true;
  late void Function(String text) hear;
  late void Function() finish;

  @override
  Future<VoiceStart> start({required void Function(String text) onText, required void Function() onStopped}) async {
    hear = onText;
    finish = onStopped;
    return available ? VoiceStart.listening : VoiceStart.unavailable;
  }

  @override
  Future<void> stop() async => finish();
}
