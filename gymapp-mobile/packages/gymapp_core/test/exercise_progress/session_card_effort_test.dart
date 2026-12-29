import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// Every session's card kept a place for "تقييم المدرب" and showed a dash in it.
void main() {
  Future<void> open(WidgetTester tester, {Map<String, dynamic>? recap, int? minutes}) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SessionFeed(
              board: ExerciseProgressModel.fromJson({
                'summary': <String, dynamic>{},
                'exercises': <Object>[],
                'sessions': [
                  {'sessionId': 's1', 'sessionNumber': 1, 'date': '2026-11-01', 'durationMinutes': minutes, 'coachRecap': recap},
                ],
              }),
              month: const ProgressMonth(2026, 11),
              strings: const ExerciseProgressStrings(true),
              onOpenSession: (_) {},
              now: DateTime(2026, 11, 2),
            ),
          ),
        ),
      ));

  testWidgets('a session the coach did not rate shows its length, not an empty rating', (tester) async {
    await open(tester, minutes: 50);
    expect(find.text('تقييم المدرب'), findsNothing);
    expect(find.text('المدة'), findsOneWidget);
    expect(find.text('50 دقيقة'), findsOneWidget);
  });

  testWidgets('with no length either, nothing stands there', (tester) async {
    await open(tester);
    expect(find.text('تقييم المدرب'), findsNothing);
    expect(find.text('المدة'), findsNothing);
  });

  testWidgets('a rated session keeps its rating', (tester) async {
    await open(tester, minutes: 50, recap: {'feedback': 'Strong', 'effortRating': 4});
    expect(find.text('تقييم المدرب'), findsOneWidget);
  });
}
