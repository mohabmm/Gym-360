import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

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

  test('the copy of my data is a readable file of what the server sent', () {
    final file = SharedFile.myData({'data': {'name': 'منى'}});

    expect((file.name, file.mimeType), ('my_gym360_data.json', 'application/json'));
    expect(utf8.decode(file.bytes), '{\n  "data": {\n    "name": "منى"\n  }\n}');
  });
}
