import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/logic/quick_add.dart';

void main() {
  (String, String, bool)? parse(String text) {
    final entry = parseQuickAdd(text);
    return entry == null ? null : (entry.prompt, entry.answer, entry.looksLikeDecision);
  }

  test('reads something to save', () {
    expect(parse('lunch = dal and rice'), ('Lunch', 'dal and rice', true));
    expect(parse('lunch equals dal'), ('Lunch', 'dal', true));
    expect(parse('gate code is 4821'), ('Gate code', '4821', false));
    expect(parse('Remember that the gate code is 4821'), ('Gate code', '4821', false));
    expect(parse("Rohit's birthday is 4 March"), ("Rohit's birthday", '4 March', false));
    expect(parse('dinner is soup'), ('Dinner', 'soup', true));
    expect(parse('Rohit is vegetarian'), ('Rohit', 'vegetarian', false));
    expect(parse('iPhone pin=1234'), ('iPhone pin', '1234', false));
  });

  test('never changes the answer, which may be a password', () {
    expect(parse('wifi password = correct horse=9')?.$2, 'correct horse=9');
  });

  test('leaves searches alone', () {
    for (final search in [
      'lunch',
      'what is the gate code',
      "what's the wifi password",
      'who is Rohit',
      'is Rohit vegetarian',
      'where are my keys',
      'the gate code is?',
      'gate code is',
      'lunch =',
      '= dal',
      'this is it',
      '',
    ]) {
      expect(parse(search), isNull, reason: search);
    }
  });

  test('leaves shared links and long texts alone', () {
    expect(parse('https://example.com/?a=b'), isNull);
    expect(parse('Dear all,\nthe gate code is 4821'), isNull);
  });

  test('splits several answers', () {
    List<String> choices(String text) => parseQuickAdd(text)!.choices;
    expect(choices('lunch = dal or roti or Dal'), ['dal', 'roti']);
    expect(choices('lunch = dal / roti'), ['dal', 'roti']);
    expect(choices('sugar = 1/2 cup, stirred'), ['1/2 cup, stirred']);
  });
}
