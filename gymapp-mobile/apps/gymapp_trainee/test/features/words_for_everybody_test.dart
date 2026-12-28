import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Words that take the reader for a man; the member may be a woman.
final _toAMan = RegExp(r"'[^'\n]*(عايز|عاوز|محتاج|متأكد|مستعد|حابب)\s[^'\n]*'");

void main() {
  test('nothing the member reads takes the member for a man', () {
    final found = [
      for (final folder in ['lib', '../../packages/gymapp_core/lib'])
        for (final file in Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
          for (final words in _toAMan.allMatches(file.readAsStringSync())) '${file.path}: ${words[0]}',
    ];

    expect(found, isEmpty);
  });
}
