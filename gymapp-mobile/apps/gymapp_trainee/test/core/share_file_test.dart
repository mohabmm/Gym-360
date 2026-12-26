import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/core/share_file.dart';

void main() {
  test('a shared file goes to the share sheet as bytes with its name, so the web link can share it too', () async {
    final file = SharedFile(bytes: Uint8List.fromList([1, 2, 3]), name: 'my_gym360_data.json', mimeType: 'application/json');

    final params = file.params(text: 'hello', origin: const Rect.fromLTWH(0, 0, 10, 10));

    expect(await params.files!.single.readAsBytes(), [1, 2, 3]);
    expect(params.files!.single.mimeType, 'application/json');
    expect(params.fileNameOverrides, ['my_gym360_data.json']);
    expect(params.text, 'hello');
    expect(params.sharePositionOrigin, const Rect.fromLTWH(0, 0, 10, 10));
  });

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
