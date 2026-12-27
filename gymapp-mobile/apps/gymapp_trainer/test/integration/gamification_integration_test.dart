import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/gamification/presentation/screens/my_ratings_dashboard_screen.dart';

import 'helpers/coach_page.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// "My Ratings": what clients gave the coach, in a gym that has ratings on. (These tests used to
/// send the request themselves and check an answer the server never gives.)
Future<TestApiClient> _open(WidgetTester tester, Map<String, dynamic> profile) async {
  final t = buildTestApiClient();
  t.adapter.onGet(ApiEndpoints.trainerPublicProfile(kTrainer), respond: (_) => t.adapter.ok(profile));
  final container = (await tester.runAsync(() => signedInCoach(t)))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, const MyRatingsDashboardScreen());
  return t;
}

void main() {
  testWidgets("the coach sees their own rating, their months as best coach and what clients said", (tester) async {
    final t = await _open(tester, Samples.trainerPublicProfile());

    final asked = t.requestWhere(method: 'GET', path: '/api/v1/gamification/trainers/$kTrainerId/public-profile');
    expect(asked.q('gymId'), kGymId);
    expect(find.text('4.7'), findsOneWidget);
    expect((find.byIcon(Icons.star).evaluate().length, find.byIcon(Icons.star_half).evaluate().length), (4, 1));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Great coach!'), findsOneWidget);
    expect(find.textContaining('ratings'), findsNothing, reason: 'the server sends no count: none is made up');
  });

  testWidgets('a coach nobody has rated yet is told so, not given 0.0 stars', (tester) async {
    await _open(tester, {
      ...Samples.trainerPublicProfile(),
      'displayRating': 0,
      'coachOfTheMonthCount': 0,
      'testimonials': <Object>[],
    });

    expect(find.text('No ratings yet'), findsOneWidget);
    expect(find.text('0.0'), findsNothing);
    expect(find.text('No testimonials yet'), findsOneWidget);
  });
}
