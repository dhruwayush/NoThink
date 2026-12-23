import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../screens/decision_form_screen.dart';
import '../screens/memory_form_screen.dart';

/// Centers content and limits its width on large screens.
class ContentWidth extends StatelessWidget {
  final Widget child;
  const ContentWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppTheme.maxContentWidth),
          child: child,
        ),
      );
}

/// The two ways to save something. [prompt] pre-fills the new item.
class AddButtons extends StatelessWidget {
  final String prompt;
  const AddButtons({super.key, this.prompt = ''});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => open(DecisionFormScreen(initialPrompt: prompt)),
            icon: const Icon(Icons.call_split, size: 20, color: AppTheme.decision),
            label: const Text('Add decision', textAlign: TextAlign.center),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => open(MemoryFormScreen(initialPrompt: prompt)),
            icon: const Icon(Icons.lightbulb_outline, size: 20, color: AppTheme.memory),
            label: const Text('Add memory', textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}

/// Explains an empty or failed screen and what to do about it.
class ScreenMessage extends StatelessWidget {
  final String title;
  final String body;
  final Widget? action;

  const ScreenMessage({super.key, required this.title, required this.body, this.action});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: text.titleLarge),
          const SizedBox(height: 8),
          Text(body, style: text.bodyLarge!.copyWith(color: AppTheme.textMuted)),
          if (action != null) ...[const SizedBox(height: 24), action!],
        ],
      ),
    );
  }
}

/// Shown when saved items can't be read.
class LoadError extends StatelessWidget {
  const LoadError({super.key});

  @override
  Widget build(BuildContext context) => const ScreenMessage(
        title: "Your saved items didn't load",
        body: 'Close the app and open it again. Nothing has been deleted.',
      );
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    // Longer messages stay up long enough to read.
    ..showSnackBar(SnackBar(content: Text(message), duration: Duration(seconds: message.length > 40 ? 5 : 2)));
}
