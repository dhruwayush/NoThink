import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/logic/intent_detection_service.dart';

void main() {
  const cases = {
    'What should I eat?': UserIntent.decision,
    'what to wear': UserIntent.decision,
    'pick a movie': UserIntent.decision,
    'who is Rohit': UserIntent.recall,
    "what's the wifi password": UserIntent.recall,
    'Wi-Fi at home': UserIntent.recall,
    'gate pin': UserIntent.recall,
    // Contain "pin" and "code" only inside other words.
    'shopping list': UserIntent.ambiguous,
    'decoder ring': UserIntent.ambiguous,
    '': UserIntent.ambiguous,
    '?!': UserIntent.ambiguous,
  };

  cases.forEach((query, expected) {
    test('"$query" is ${expected.name}', () {
      expect(IntentDetectionService().detectIntent(query), expected);
    });
  });
}
