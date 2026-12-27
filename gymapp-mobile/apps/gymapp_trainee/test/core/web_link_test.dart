import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no screen of the member app reaches for dart:io: it does not exist on the web link', () {
    final offenders = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains("import 'dart:io'"))
        .map((f) => f.path)
        .toList();

    expect(offenders, isEmpty);
  });
}
