import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/test_api_client.dart';

/// The wedding, the summer, Ramadan: the coach writes it once and it was only inside the edit sheet.
late TestApiClient t;

Future<void> _openClient(WidgetTester tester) async {
  final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.ptGoalRoadmap});
  await app.go('/clients/client-1');
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });

  final day = DateUtils.addDaysToDate(DateUtils.dateOnly(DateTime.now()), 63);

  void trainsFor(DateTime date) => t.adapter.onGet(ApiEndpoints.clientProgressJourney(kClient),
      respond: (_) => t.adapter.ok({
            'userId': kClientId,
            'entries': <Object>[],
            'goal': {'goal': 'LoseFat', 'targetWeight': 90, 'eventType': 'Wedding', 'eventLabel': "Brother's wedding", 'eventDate': date.toIso8601String().substring(0, 10)},
          }));

  testWidgets('what the client trains for, and how long is left, stands on the page', (tester) async {
    trainsFor(day);
    await _openClient(tester);

    expect(find.text("Brother's wedding"), findsOneWidget);
    expect(find.textContaining('9 weeks to go'), findsOneWidget);
    await tapAndSettle(tester, find.widgetWithText(Tab, 'Progress'));
    expect(find.text("Brother's wedding"), findsOneWidget);
  });

  testWidgets('a day that has passed is not counted down to', (tester) async {
    trainsFor(DateUtils.addDaysToDate(day, -70));
    await _openClient(tester);
    expect(find.byKey(const ValueKey('client-occasion')), findsNothing);
  });
}

