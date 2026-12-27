import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The app's charts run left to right in Arabic too, so a rise goes up to the right there.
/// Material flips its trend arrows in Arabic, and the flipped rise reads as a fall.
void main() {
  final trends = {
    'up': (TrendIcons.up, Icons.trending_up),
    'up, outlined': (TrendIcons.upOutlined, Icons.trending_up_outlined),
    'up, rounded': (TrendIcons.upRounded, Icons.trending_up_rounded),
    'down': (TrendIcons.down, Icons.trending_down),
  };

  for (final MapEntry(key: name, value: (ours, material)) in trends.entries) {
    testWidgets('"$name" is Material\'s arrow, drawn the same way in Arabic', (tester) async {
      await tester.pumpWidget(Directionality(textDirection: TextDirection.rtl, child: Icon(ours)));

      expect((ours.codePoint, ours.fontFamily), (material.codePoint, material.fontFamily));
      expect(find.descendant(of: find.byType(Icon), matching: find.byType(Transform)), findsNothing);
    });
  }

  test('no screen of the three apps uses the arrows that turn round', () {
    final sources = [
      for (final folder in ['lib', '../../apps/gymapp_trainee/lib', '../../apps/gymapp_trainer/lib', '../../apps/gymapp_gym/lib'])
        ...Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')),
    ];
    final turning = RegExp(r'(?<![\w/`])Icons\.trending_(up|down)');

    expect(sources.length, greaterThan(400));
    expect([for (final file in sources) if (turning.hasMatch(file.readAsStringSync())) file.path], isEmpty);
  });
}
