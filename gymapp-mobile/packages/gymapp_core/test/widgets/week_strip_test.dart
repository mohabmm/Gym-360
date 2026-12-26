import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

Future<void> _pump(WidgetTester tester, DateTime now, ValueChanged<int> onPick) => tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: WeekStrip(
            selected: now.weekday % 7,
            onPick: onPick,
            shortName: const DietStrings(true).weekdayShort,
            fullName: const DietStrings(true).weekday,
            now: now,
          ),
        ),
      ),
    ));

void main() {
  testWidgets('the week runs from Saturday, over the end of a month, and a tap gives the day', (tester) async {
    int? picked;
    await _pump(tester, DateTime(2026, 12, 30), (day) => picked = day);

    for (final date in ['26', '27', '28', '29', '30', '31', '1']) {
      expect(find.text(date), findsOneWidget);
    }
    await tester.tap(find.text('1'));
    expect(picked, 5, reason: 'Friday 1 January');
  });

  testWidgets('on Saturday the week starts today, on Friday it ends today', (tester) async {
    await _pump(tester, DateTime(2026, 12, 26), (_) {});
    expect((find.text('26').evaluate().length, find.text('1').evaluate().length), (1, 1));

    await _pump(tester, DateTime(2026, 12, 25), (_) {});
    expect((find.text('19').evaluate().length, find.text('25').evaluate().length), (1, 1));
  });
}
