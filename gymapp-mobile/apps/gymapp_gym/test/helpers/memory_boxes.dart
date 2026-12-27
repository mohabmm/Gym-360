import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Opens the phone's saved boxes in memory for each test of the file: nothing is kept
/// between tests and nothing touches the disk.
void useMemoryBoxes(List<String> names) {
  setUp(() async {
    for (final name in names) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });
  tearDown(Hive.close);
}
