import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/pt_sessions_screen.dart';

import '../features/home/journey_fixtures.dart';
import 'member_fixtures.dart';
import 'phone_harness.dart';
import 'session_fixtures.dart';

/// Scrolls the list down until the widget with [key] is built and on screen.
Future<void> _scrollTo(WidgetTester tester, String key) =>
    tester.scrollUntilVisible(find.byKey(Key(key)), 200, scrollable: find.byType(Scrollable).first);

void main() {
  onEveryPhone('My sessions fits with a long coach name and large text', (tester, phone) async {
    await PhoneScene(const PtSessionsScreen(), overrides: ptMember(longNamesPackage)).show(tester, phone);

    await _scrollTo(tester, 'session_card_s1');
    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('My sessions fits in English and dark mode', (tester, phone) async {
    final scene = PhoneScene(
      const PtSessionsScreen(),
      overrides: ptMember(runningPackage),
      locale: const Locale('en'),
      brightness: Brightness.dark,
    );
    await scene.show(tester, phone);

    await _scrollTo(tester, 'session_card_s1');
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('the count on My sessions is every session logged as done, not only those with exercises',
      (tester) async {
    await PhoneScene(const PtSessionsScreen(), overrides: ptMember(runningPackage)).show(tester, Phone.iphone);

    await _scrollTo(tester, 'sessions_count');
    final count = tester.widget<Text>(find.descendant(of: find.byKey(const Key('sessions_count')), matching: find.byType(Text)));
    expect(count.data, '5 حصص');
  });

  testWidgets('a long history shows a screenful, and "show older" brings the rest', (tester) async {
    final many = [for (var i = 1; i <= 35; i++) loggedSession('h$i', DateTime(2026, 11, 1).add(Duration(days: i)))];
    await PhoneScene(
      const PtSessionsScreen(),
      overrides: [...ptMember(runningPackage), mySessionsAllProvider.overrideWith((ref) async => many)],
    ).show(tester, Phone.iphone);

    await _scrollTo(tester, 'sessions_show_older');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('session_card_h1'), skipOffstage: false), findsNothing, reason: 'the oldest is beyond the first 30');
    await tester.tap(find.byKey(const Key('sessions_show_older')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, 'session_card_h1');
    expect(find.byKey(const Key('sessions_show_older')), findsNothing);
  });

  testWidgets('a session with recorded exercises shows how many, the kilos and the record', (tester) async {
    await PhoneScene(const PtSessionsScreen(), overrides: ptMember(runningPackage)).show(tester, Phone.iphone);

    await _scrollTo(tester, 'session_card_s3');
    final card = find.byKey(const Key('session_card_s3'));
    expect(find.descendant(of: card, matching: find.text('تمرين واحد')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('1.9 طن')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('رقم قياسي جديد')), findsOneWidget);
  });
}
