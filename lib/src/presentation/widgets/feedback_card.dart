import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/decision.dart';
import '../../logic/choices.dart';
import '../providers/decision_provider.dart';
import 'common.dart';

/// Asks whether the answer that was last used worked.
class FeedbackCard extends ConsumerWidget {
  final Decision decision;
  const FeedbackCard({super.key, required this.decision});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void update(Decision updated) => ref.read(decisionsProvider.notifier).updateDecision(updated);
    void rate({required bool worked}) {
      update(decision.rated(worked: worked));
      showMessage(context, worked ? "Good. You'll see it sooner." : "OK. You'll see it later.");
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 6, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: AppTheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Did “${decision.awaitingFeedbackFor}” work?',
              style: Theme.of(context).textTheme.titleMedium,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'It worked',
            icon: const Icon(Icons.thumb_up_outlined, color: AppTheme.text),
            onPressed: () => rate(worked: true),
          ),
          IconButton(
            tooltip: "It didn't work",
            icon: const Icon(Icons.thumb_down_outlined, color: AppTheme.text),
            onPressed: () => rate(worked: false),
          ),
          IconButton(
            tooltip: "Don't ask",
            icon: const Icon(Icons.close, size: 20),
            onPressed: () => update(decision.copyWith(awaitingFeedbackFor: null)),
          ),
        ],
      ),
    );
  }
}
