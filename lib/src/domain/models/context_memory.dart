import 'package:freezed_annotation/freezed_annotation.dart';

part 'context_memory.freezed.dart';
part 'context_memory.g.dart';

@freezed
abstract class ContextMemory with _$ContextMemory {
  const factory ContextMemory({
    required String id,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'entity_type') required String entityType, // person, place, thing
    @JsonKey(name: 'entity_name') required String entityName,
    required String memory,
    @Default([]) List<String> tags,
    @Default('medium') String priority,

    /// The date to be reminded about. Only the day counts, not the time.
    @JsonKey(name: 'remind_on') DateTime? remindOn,
    @JsonKey(name: 'remind_yearly') @Default(false) bool remindYearly,
    @JsonKey(name: 'remind_days_before') @Default(1) int remindDaysBefore,

    /// When the reminder was last set or changed.
    @JsonKey(name: 'remind_set_at') DateTime? remindSetAt,
    @JsonKey(name: 'last_triggered') DateTime? lastTriggered,
    @JsonKey(name: 'created_at') required DateTime createdAt,
  }) = _ContextMemory;

  factory ContextMemory.fromJson(Map<String, dynamic> json) => _$ContextMemoryFromJson(json);
}
