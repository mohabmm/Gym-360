import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_cards.dart';
import 'package:gymapp_trainee/features/membership/presentation/screens/membership_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/progress_overview.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../features/home/journey_fixtures.dart';
import 'member_fixtures.dart';
import 'phone_harness.dart';
import 'session_fixtures.dart';

const _homeCards = Scaffold(
  body: SingleChildScrollView(
    padding: EdgeInsets.all(12),
    child: Column(children: [JourneyHeroCard(), SizedBox(height: 8), LatestSessionCard(), NextMilestoneCard()]),
  ),
);

void main() {
  onEveryPhone('the home cards fit with a long coach name and large text', (tester, phone) async {
    await PhoneScene(_homeCards, overrides: ptMember(longNamesPackage)).show(tester, phone);

    expect(find.byKey(const Key('journey_hero')), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('home counts every session logged as done, the same number My sessions lists', (tester) async {
    await PhoneScene(_homeCards, overrides: ptMember(runningPackage)).show(tester, Phone.iphone);

    // Five sessions were logged; the coach recorded exercises in three of them.
    final stats = find.byKey(const Key('journey_stats'));
    expect(find.descendant(of: stats, matching: find.text('5')), findsOneWidget);
    expect(find.descendant(of: stats, matching: find.text('حصص مع الكابتن')), findsOneWidget);
  });

  // The coach may log a session as done without its exercises: it still happened.
  testWidgets("today's session without recorded exercises is home's last session and ticks this week", (tester) async {
    final today = loggedSession('now', DateTime.now());
    await PhoneScene(_homeCards, overrides: [
      ...ptMember(runningPackage),
      mySessionsAllProvider.overrideWith((ref) async => [...fiveLoggedSessions(), today]),
    ]).show(tester, Phone.iphone);

    expect(find.text('آخر حصة: النهارده'), findsOneWidget);
    final week = find.byKey(const Key('journey_week'));
    expect(find.descendant(of: week, matching: find.text('حصة واحدة')), findsOneWidget);
    expect(find.descendant(of: week, matching: find.byIcon(Icons.check_rounded)), findsOneWidget);
  });

  testWidgets("today's session without recorded exercises is ticked in the progress overview's week", (tester) async {
    await PhoneScene(const Scaffold(body: ProgressOverview()), overrides: [
      ...ptMember(runningPackage),
      mySessionsAllProvider.overrideWith((ref) async => [loggedSession('now', DateTime.now())]),
    ]).show(tester, Phone.iphone);

    final week = find.byKey(const Key('overview_week'));
    await tester.scrollUntilVisible(week, 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: week, matching: find.byIcon(Icons.check)), findsOneWidget);
  });

  onEveryPhone('My packages fits with long package and coach names', (tester, phone) async {
    await PhoneScene(const MembershipScreen(), overrides: ptMember(longNamesPackage)).show(tester, phone);

    expect(find.byKey(Key('running_package_${longNamesPackage.id}')), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('the progress overview fits with large text', (tester, phone) async {
    await PhoneScene(const Scaffold(body: ProgressOverview()), overrides: ptMember(runningPackage)).show(tester, phone);

    await tester.scrollUntilVisible(find.byKey(const Key('overview_top_lifts')), 200, scrollable: find.byType(Scrollable).first);
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('the progress overview counts sessions the same way as My sessions', (tester) async {
    await PhoneScene(const Scaffold(body: ProgressOverview()), overrides: ptMember(runningPackage)).show(tester, Phone.iphone);

    await tester.scrollUntilVisible(find.byKey(const Key('overview_sessions')), 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<Text>(find.byKey(const Key('overview_sessions'))).data, '5');
  });
}
