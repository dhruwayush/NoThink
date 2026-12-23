import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nothink/src/logic/backup.dart';

import '../support/fakes.dart';

void main() {
  final backup = Backup(
    decisions: [decision('दोपहर का खाना', choice: 'दाल 🍛', others: ['Roti'], timeOfDay: 'midday', score: 0.5)],
    memories: [memory('Gate', '"1234"\n#', tags: ['Home'], remindOn: DateTime(2026, 3, 4), yearly: true)],
    createdAt: DateTime(2025, 6, 10),
  );
  Matcher failsWith(String message) =>
      throwsA(isA<BackupException>().having((e) => e.message, 'message', contains(message)));
  Backup read(Object json) => Backup.decode(utf8.encode(jsonEncode(json)));

  test('everything survives the round trip', () {
    final copy = Backup.decode(utf8.encode(backup.encode()));
    expect(copy.decisions, backup.decisions);
    expect(copy.memories, backup.memories);
    expect(copy.createdAt, backup.createdAt);
  });

  test('reads data copied out of older versions', () {
    final copy = read({
      'decisions': [backup.decisions.single.toJson()],
      'memories': <Object>[],
    });
    expect((copy.decisions.length, copy.createdAt), (1, null));
  });

  test('explains files it cannot use', () {
    expect(() => Backup.decode([0xff, 0xd8, 0xff]), failsWith("isn't a NoThink backup"));
    expect(() => Backup.decode([]), failsWith("isn't a NoThink backup"));
    expect(() => read(['a']), failsWith("isn't a NoThink backup"));
    expect(() => read({'decisions': 1, 'memories': 2}), failsWith("isn't a NoThink backup"));
    expect(() => read({'version': 2, 'decisions': <Object>[], 'memories': <Object>[]}), failsWith('newer version'));
    for (final bad in <Object>[
      'text',
      {'id': 'x'},
      {...backup.decisions.single.toJson(), 'created_at': 'never'},
    ]) {
      expect(() => read({'decisions': [bad], 'memories': <Object>[]}), failsWith('damaged'));
    }
  });
}
