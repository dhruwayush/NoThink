import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/saved_item.dart';
import '../screens/recall_detail_screen.dart';

/// A saved item with its answer as the most prominent thing on it.
class AnswerCard extends StatelessWidget {
  final SavedItem item;

  /// Shows the answer larger, for the best match of a search.
  final bool featured;

  const AnswerCard({super.key, required this.item, this.featured = false});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final facts = [
      if (item.choiceCount > 1) '${item.choiceCount} answers',
      if (item.useCount > 0) 'Used ${item.useCount}×',
      if (item.isLocked) 'Locked',
    ];
    return Material(
      color: featured ? AppTheme.surfaceHigh : AppTheme.surface,
      borderRadius: BorderRadius.circular(AppTheme.radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => RecallDetailScreen(item: item.source)),
        ),
        child: Padding(
          padding: EdgeInsets.all(featured ? 24 : 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  KindIcon(isDecision: item.isDecision),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(item.prompt, style: text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
              SizedBox(height: featured ? 14 : 8),
              Text(
                item.answer,
                style: featured ? text.headlineMedium : text.titleLarge,
                maxLines: featured ? 6 : 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (facts.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(facts.join(' · '), style: text.labelMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Marks an item as a decision (blue) or a memory (amber).
class KindIcon extends StatelessWidget {
  final bool isDecision;
  final double size;

  const KindIcon({super.key, required this.isDecision, this.size = 18});

  @override
  Widget build(BuildContext context) => Icon(
        isDecision ? Icons.call_split : Icons.lightbulb_outline,
        size: size,
        color: isDecision ? AppTheme.decision : AppTheme.memory,
        semanticLabel: isDecision ? 'Decision' : 'Memory',
      );
}
