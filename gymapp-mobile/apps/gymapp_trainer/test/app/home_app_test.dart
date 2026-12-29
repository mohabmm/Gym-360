import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/home/presentation/screens/trainer_home_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The first screen a coach sees: what is on it in each kind of gym, and where each part leads.
late TestApiClient t;

const _booking = FeatureFlagKeys.schedulingBooking;
const _everything = {_booking, FeatureFlagKeys.trainingWorkouts, FeatureFlagKeys.communicationChat};

final _now = DateTime.now();

/// One of today's sessions with [client]'s name on its card; [hour] may be over already.
Map<String, dynamic> _session(String id, String status, {int hour = 23}) => {
      ...Samples.session(id: id, status: status),
      'scheduledAt': DateTime(_now.year, _now.month, _now.day, hour, 58).toIso8601String(),
    };

void _today(List<Map<String, dynamic>> sessions, {int waiting = 0}) => t.adapter.onGet(ApiEndpoints.sessions, respond: (r) {
      final requests = [for (var i = 0; i < waiting; i++) _session('r$i', 'Pending')];
      return t.adapter.ok({'items': r.q('status') == null ? sessions : requests, 'totalCount': 1});
    });

Finder _onHome(String text) => find.descendant(of: find.byType(TrainerHomeScreen), matching: find.text(text));

/// The big number on the card with this [label].
String _number(WidgetTester tester, Finder label) =>
    tester.widget<StatCard>(find.ancestor(of: label, matching: find.byType(StatCard)).first).value;

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('a personal training gym', _ptGymTests);
  group('a gym with bookings', _bookingTests);
  group('the "Start Session" button', _startSessionTests);
}

void _ptGymTests() {
  test('the greeting changes at noon and at five', () {
    (String, String) at(int hour, [int minute = 0]) {
      final now = DateTime(2026, 12, 27, hour, minute);
      return (greetingAt(now, isArabic: true), greetingAt(now, isArabic: false));
    }

    expect(at(11, 59), ('صباح الخير،', 'Good morning,'));
    expect(at(12), ('مساء الخير،', 'Good afternoon,'));
    expect(at(16, 59), ('مساء الخير،', 'Good afternoon,'));
    expect(at(17), ('مساء الخير،', 'Good evening,'));
  });
  _ratingTests();

  testWidgets("greets the coach and shows only what the gym has", (tester) async {
    await openCoachApp(tester, t);

    expect(_onHome('Coach Omar Hassan'), findsOneWidget);
    expect(_number(tester, _onHome('Clients')), '1');
    for (final missing in ['Pending', 'Messages', "Today's Schedule", 'Quick Actions']) {
      expect(_onHome(missing), findsNothing, reason: missing);
    }
    expect(find.byTooltip('Messages'), findsNothing);
  });

  testWidgets('with big letters his name is still whole', (tester) async {
    t.adapter.onGet(ApiEndpoints.profile,
        respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'firstName': 'عبدالرحمن', 'lastName': 'عبدالعزيز الشرقاوي'}));
    await openCoachApp(tester, t);
    tester.view.physicalSize = const Size(360, 740) * tester.view.devicePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final name = tester.renderObject<RenderParagraph>(_onHome('Coach عبدالرحمن عبدالعزيز الشرقاوي'));
    expect(name.didExceedMaxLines, isFalse);
  });

  testWidgets('a gym with chat only gets no "Quick actions" of one tile: chat is on the top bar and in a card', (tester) async {
    await openCoachApp(tester, t, features: {FeatureFlagKeys.communicationChat});

    expect(_onHome('Quick Actions'), findsNothing);
    expect(find.byTooltip('Messages'), findsOneWidget);
  });

  testWidgets('the quick actions fit a small phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openCoachApp(tester, t, features: _everything, phone: const Size(360, 2400));

    expect(_onHome('Build Workout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the menu promises only what Settings has in every gym', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.more);
    expect(find.text('Language, look and password'), findsOneWidget);
    expect(find.text('Language & notifications'), findsNothing);
  });

  testWidgets('the client card and "View All" open the clients tab', (tester) async {
    final app = await openCoachApp(tester, t);
    for (final way in ['Clients', 'View All']) {
      await tapAndSettle(tester, _onHome(way).first);
      expect(app.at, AppRoutes.clients, reason: way);
      await tapAndSettle(tester, find.text('Home'));
    }
  });
}

void _ratingTests() {
  testWidgets('the month has an average rating only where the gym rates coaches', (tester) async {
    await openCoachApp(tester, t);
    expect(_onHome('New Clients'), findsOneWidget);
    expect(_onHome('Avg Rating'), findsNothing);
  });

  testWidgets('a coach nobody rated yet has no rating, not a zero', (tester) async {
    t.adapter.onGet(ApiEndpoints.trainerPublicProfile(kTrainer),
        respond: (_) => t.adapter.ok({...Samples.trainerPublicProfile(), 'displayRating': 0}));
    await openCoachApp(tester, t, features: {FeatureFlagKeys.ptCoachRatings});
    expect(_onHome('Avg Rating'), findsOneWidget);
    expect(_onHome('-'), findsOneWidget);
    expect(_onHome('0.0'), findsNothing);
  });
}

void _bookingTests() {
  testWidgets('every button leads where it says', (tester) async {
    _today([], waiting: 2);
    t.adapter.onGet(ApiEndpoints.conversations,
        respond: (_) => t.adapter.ok([{...Samples.conversation(), 'unreadCount': 4}]));
    final app = await openCoachApp(tester, t, features: _everything);
    expect((_number(tester, _onHome('Pending')), _number(tester, _onHome('Messages'))), ('2', '4'));
    expect(_onHome('No sessions today'), findsOneWidget);

    for (final (label, address) in [
      ('Pending', AppRoutes.bookingRequests),
      ('Messages', AppRoutes.chatList),
      ('Build Workout', AppRoutes.workoutBuilder),
      ('Chat', AppRoutes.chatList),
    ]) {
      await tapAndSettle(tester, _onHome(label));
      expect(app.at, address, reason: label);
      await app.back();
    }
    await tapAndSettle(tester, find.byTooltip('Messages'));
    expect(app.at, AppRoutes.chatList);
    await app.back();
    // With nothing to start the coach picks a session from the schedule.
    for (final label in ['Schedule', 'Start Session']) {
      await tapAndSettle(tester, _onHome(label));
      expect(app.at, AppRoutes.schedule, reason: label);
      await tapAndSettle(tester, find.text('Home'));
    }
  });

  testWidgets('today shows who comes and what became of each session; only one still to do opens', (tester) async {
    _today([_session('done', 'Completed', hour: 0), _session('next', 'Confirmed')]);
    final app = await openCoachApp(tester, t, features: {_booking});
    expect(_onHome('Mona Ali'), findsNWidgets(2 + 1), reason: 'the two sessions, and once under "My clients"');
    expect(_onHome('Done'), findsOneWidget);
    expect(_onHome('NEXT'), findsOneWidget);

    await tapAndSettle(tester, _onHome('Done'));
    expect(app.at, AppRoutes.home);
    await tapAndSettle(tester, _onHome('NEXT'));
    expect(app.at, '/sessions/next/live');
  });

  testWidgets('what cannot load is never shown as a zero or a day off', (tester) async {
    var broken = true;
    dynamic answer(Object? body) => broken ? t.adapter.error(500) : t.adapter.ok(body);
    t.adapter
      ..onGet(ApiEndpoints.sessions, respond: (_) => answer({'items': <Object>[], 'totalCount': 0}))
      ..onGet(ApiEndpoints.sessionStats, respond: (_) => answer({'completedCount': 58}))
      ..onGet(ApiEndpoints.gymMembers(kGym), respond: (_) => answer({'items': [Samples.clientUser()], 'totalCount': 7}));
    await openCoachApp(tester, t, features: {_booking});
    expect(_onHome('No sessions today'), findsNothing);
    expect(_number(tester, _onHome('Clients')), '-');
    expect(_onHome('0'), findsOneWidget, reason: 'only "new clients": the packages did load');

    broken = false;
    final failed = find.ancestor(of: find.textContaining("today's sessions"), matching: find.byType(AppErrorWidget));
    await tapAndSettle(tester, find.descendant(of: failed, matching: find.text('Retry')));
    expect(_onHome('No sessions today'), findsOneWidget);
    expect(_number(tester, _onHome('Clients')), '7');
    expect(_onHome('58'), findsOneWidget);
  });
}

void _startSessionTests() {
  testWidgets('"Start Session" goes on with the one under way before the next one', (tester) async {
    _today([_session('next', 'Confirmed', hour: 1), _session('later', 'Scheduled'), _session('running', 'InProgress')]);
    final app = await openCoachApp(tester, t, features: {_booking});
    expect(_onHome('In Progress'), findsOneWidget, reason: 'begun early, before its own time');

    await tapAndSettle(tester, _onHome('Start Session'));
    expect(app.at, '/sessions/running/live');
  });

  testWidgets('"Start Session" opens the earliest one of today', (tester) async {
    _today([_session('later', 'Scheduled'), _session('next', 'Confirmed', hour: 1)]);
    final app = await openCoachApp(tester, t, features: {_booking});
    await tapAndSettle(tester, _onHome('Start Session'));
    expect(app.at, '/sessions/next/live');
  });
}
