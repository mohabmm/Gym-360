import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/availability_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// The coach's working hours: Sunday 10 to 12 already saved.
Future<TestApiClient> _openAvailability(WidgetTester tester) async {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.trainerAvailability,
        respond: (_) => t.adapter.ok({
              'weeklySlots': [
                {'dayOfWeek': 'sunday', 'startTime': '10:00:00', 'endTime': '12:00:00'},
              ],
            }))
    ..onPut(ApiEndpoints.trainerAvailability, respond: (_) => t.adapter.error(500, code: 'SERVER'));
  final container = (await tester.runAsync(() => signedInCoach(t)))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, const AvailabilityScreen());
  return t;
}

/// Types [hour]:[minute] (PM) in the time picker that is open and confirms it.
Future<void> _pickEvening(WidgetTester tester, String hour, String minute) async {
  await tapAndSettle(tester, find.byIcon(Icons.keyboard_outlined));
  await tapAndSettle(tester, find.text('PM'));
  await tester.enterText(find.byType(TextField).first, hour);
  await tester.enterText(find.byType(TextField).last, minute);
  await tapAndSettle(tester, find.text('OK'));
}

void main() {
  testWidgets('two quick taps save the working hours once', (tester) async {
    final t = await _openAvailability(tester);

    // Both taps land before the button is redrawn as busy.
    final save = tester.widget<AppButton>(find.byType(AppButton)).onPressed!;
    save();
    save();
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.where((r) => r.method == 'PUT'), hasLength(1));
  });

  testWidgets('a slot starting at 23:15 is offered 23:59 as its end, not hour 24', (tester) async {
    await _openAvailability(tester);
    await tapAndSettle(tester, find.text('Add').first);

    await _pickEvening(tester, '11', '15');

    expect(find.text('End time'), findsOneWidget);
    expect(tester.widget<TimePickerDialog>(find.byType(TimePickerDialog)).initialTime, const TimeOfDay(hour: 23, minute: 59));
    unawaited(Navigator.of(tester.element(find.byType(TimePickerDialog))).maybePop());
    await tester.pumpAndSettle();
  });
}
