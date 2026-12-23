import 'dart:convert';
import '../domain/models/context_memory.dart';
import '../domain/models/decision.dart';

/// Everything the user has saved, as kept in a backup file.
class Backup {
  static const _version = 1;

  final List<Decision> decisions;
  final List<ContextMemory> memories;

  /// Unknown for data copied out of versions before 1.2.
  final DateTime? createdAt;

  const Backup({required this.decisions, required this.memories, this.createdAt});

  String encode() => const JsonEncoder.withIndent('  ').convert({
        'app': 'nothink',
        'version': _version,
        'created_at': createdAt?.toIso8601String(),
        'decisions': [for (final d in decisions) d.toJson()],
        'memories': [for (final m in memories) m.toJson()],
      });

  /// Reads the whole file before anything is restored, so a damaged one can't
  /// be restored halfway. Throws a [BackupException] if it can't be used.
  static Backup decode(List<int> bytes) {
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const BackupException("That file isn't a NoThink backup.");
    }
    if (json is! Map || json['decisions'] is! List || json['memories'] is! List) {
      throw const BackupException("That file isn't a NoThink backup.");
    }
    final version = json['version'];
    if (version is int && version > _version) {
      throw const BackupException('That backup is from a newer version of NoThink. Update the app first.');
    }
    try {
      return Backup(
        createdAt: DateTime.tryParse('${json['created_at']}'),
        decisions: [for (final d in json['decisions'] as List) Decision.fromJson(Map<String, dynamic>.from(d as Map))],
        memories: [
          for (final m in json['memories'] as List) ContextMemory.fromJson(Map<String, dynamic>.from(m as Map)),
        ],
      );
    } catch (_) {
      // The generated code throws several kinds of errors for bad data.
      throw const BackupException('That backup is damaged. Nothing was restored.');
    }
  }

  /// The items whose ids aren't in use yet. Restoring never changes or removes
  /// what is already saved.
  Backup without(Iterable<Decision> savedDecisions, Iterable<ContextMemory> savedMemories) {
    final decisionIds = {for (final d in savedDecisions) d.id};
    final memoryIds = {for (final m in savedMemories) m.id};
    return Backup(
      createdAt: createdAt,
      decisions: decisions.where((d) => !decisionIds.contains(d.id)).toList(),
      memories: memories.where((m) => !memoryIds.contains(m.id)).toList(),
    );
  }

  int get itemCount => decisions.length + memories.length;
}

class BackupException implements Exception {
  /// Written for the user.
  final String message;
  const BackupException(this.message);
}
