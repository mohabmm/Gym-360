import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

Future<Text> _shownIn(WidgetTester tester, TextDirection screen) async {
  await tester.pumpWidget(
    Directionality(textDirection: screen, child: const PhoneText('+201001234567')),
  );
  return tester.widget<Text>(find.text('+201001234567'));
}

void main() {
  testWidgets('an Arabic screen keeps the plus in front of the number', (tester) async {
    final shown = await _shownIn(tester, TextDirection.rtl);

    expect(shown.textDirection, TextDirection.ltr);
    expect(shown.textAlign, TextAlign.right);
  });

  testWidgets('an English screen keeps the number on the left', (tester) async {
    final shown = await _shownIn(tester, TextDirection.ltr);

    expect(shown.textDirection, TextDirection.ltr);
    expect(shown.textAlign, TextAlign.left);
  });
}
