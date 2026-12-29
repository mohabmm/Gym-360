import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The coach's goal window is taller than a phone: what stopped the save was written below its edge,
/// so it looked as if the button did nothing.
void main() {
  for (final (size, letters) in [(const Size(320, 568), 1.0), (const Size(360, 740), 1.6)]) {
    testWidgets('an occasion without its date is said where he looks, on ${size.width} wide, letters x$letters', (tester) async {
      await _openPicker(tester, size, letters);
      await tester.tap(find.text('خسارة الدهون').hitTestable());
      await tester.ensureVisible(find.byKey(const Key('goal_event_Wedding')));
      await tester.tap(find.byKey(const Key('goal_event_Wedding')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('goal_picker_save')));
      await tester.pumpAndSettle();
      expect(find.text('اختار تاريخ المعاد').hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('goal_event_date')).hitTestable(), findsOneWidget);
    });
  }
}

Future<void> _openPicker(WidgetTester tester, Size size, double letters) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    builder: (context, page) =>
        MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(letters)), child: page!),
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () =>
            showGoalPicker(context, strings: const ProgressJourneyStrings(true), roadmap: GoalRoadmapMode.coach),
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}
