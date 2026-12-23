import 'package:freezed_annotation/freezed_annotation.dart';

part 'decision.freezed.dart';
part 'decision.g.dart';

@freezed
abstract class Decision with _$Decision {
  const factory Decision({
    required String id,
    @JsonKey(name: 'user_id') required String userId,
    required String title,

    /// The current answer. It is the only one unless there are [otherChoices].
    @JsonKey(name: 'final_choice') required String finalChoice,

    /// Further answers to choose from, in the order they take turns.
    @JsonKey(name: 'other_choices') @Default([]) List<String> otherChoices,

    /// Picks the next answer at random instead of taking turns.
    @JsonKey(name: 'pick_randomly') @Default(false) bool pickRandomly,
    String? category,
    @JsonKey(name: 'context_tags') @Default([]) List<String> contextTags,

    /// A `DayPart` name, 'any', or null to go by the words in [title].
    @JsonKey(name: 'time_of_day') String? timeOfDay,
    @JsonKey(name: 'is_default') @Default(false) bool isDefault,
    @JsonKey(name: 'reuse_count') @Default(0) int reuseCount,

    /// From -1 (never works) to 1 (always works), from thumbs up and down.
    @JsonKey(name: 'success_score') @Default(0.0) double successScore,

    /// The answer that was last used, until it is rated or the question is closed.
    @JsonKey(name: 'awaiting_feedback_for') String? awaitingFeedbackFor,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(name: 'last_used_at') required DateTime lastUsedAt,
  }) = _Decision;

  factory Decision.fromJson(Map<String, dynamic> json) => _$DecisionFromJson(json);
}
