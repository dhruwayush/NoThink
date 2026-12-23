// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'context_memory.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ContextMemory _$ContextMemoryFromJson(Map<String, dynamic> json) =>
    _ContextMemory(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      entityType: json['entity_type'] as String,
      entityName: json['entity_name'] as String,
      memory: json['memory'] as String,
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
              const [],
      priority: json['priority'] as String? ?? 'medium',
      remindOn: json['remind_on'] == null
          ? null
          : DateTime.parse(json['remind_on'] as String),
      remindYearly: json['remind_yearly'] as bool? ?? false,
      remindDaysBefore: (json['remind_days_before'] as num?)?.toInt() ?? 1,
      remindSetAt: json['remind_set_at'] == null
          ? null
          : DateTime.parse(json['remind_set_at'] as String),
      lastTriggered: json['last_triggered'] == null
          ? null
          : DateTime.parse(json['last_triggered'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
    );

Map<String, dynamic> _$ContextMemoryToJson(_ContextMemory instance) =>
    <String, dynamic>{
      'id': instance.id,
      'user_id': instance.userId,
      'entity_type': instance.entityType,
      'entity_name': instance.entityName,
      'memory': instance.memory,
      'tags': instance.tags,
      'priority': instance.priority,
      'remind_on': instance.remindOn?.toIso8601String(),
      'remind_yearly': instance.remindYearly,
      'remind_days_before': instance.remindDaysBefore,
      'remind_set_at': instance.remindSetAt?.toIso8601String(),
      'last_triggered': instance.lastTriggered?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };
