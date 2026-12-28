import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../phone/session_fixtures.dart';
import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('my sessions, in a gym with booking', _listTests);
  group('one session', _detailTests);
  group('cancelling', _cancelTests);
  group('cancelling', _refusedCancelTests);
  group('booking', _bookingTests);
}

final _now = DateTime.now();

Map<String, dynamic> _booked(String id, Duration fromNow, {String status = 'Confirmed'}) =>
    {...sessionJson(bookedSession(id, _now.add(fromNow))), 'status': status};

/// The member's bookings, on both lists the app reads.
void _hasBooked(MemberApp app, List<Map<String, dynamic>> sessions) => app.server.answers
  ..[ApiEndpoints.upcomingSessions] = sessions
  ..[ApiEndpoints.sessions] = {'items': sessions, 'totalPages': 1};

void _bookedAllSeven(MemberApp app) => _hasBooked(app, [for (var i = 1; i <= 7; i++) _booked('b$i', Duration(days: i))]);

Future<void> _openSession(WidgetTester tester, MemberApp app, Map<String, dynamic> detail) async {
  final id = detail['id'] as String;
  app.server.answers[ApiEndpoints.sessionById(SessionId(id))] = detail;
  await app.go(tester, '/schedule/sessions/$id');
}

void _listTests() {
  memberTest('what is coming, then the past ones with the newest on top, and what is left of the package', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = flags({for (final key in everyFlag) key: true});
    await app.open(tester);

    await app.go(tester, AppRoutes.schedule);

    double top(String text) => tester.getTopLeft(find.textContaining(text).first).dy;
    expect(find.text('7 متبقية من 10'), findsOneWidget);
    expect(top('الجلسات القادمة'), lessThan(top('الجلسات السابقة')));
    expect(top('15 نوفمبر'), lessThan(top('01 نوفمبر')));
    expect(find.text('Omar'), findsNWidgets(6));
  });

  memberTest('a tap opens the session', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.schedule);

    await app.tap(tester, find.textContaining('08 نوفمبر'));

    expect(app.at, '/schedule/sessions/s3');
  });

  memberTestInBothLanguages('with everything used or booked, no more can be booked and it says why',
      given: _bookedAllSeven, (tester, app, isArabic) async {
    await app.go(tester, AppRoutes.schedule);

    final button = find.widgetWithText(FilledButton, isArabic ? 'بلغت الحد الأقصى للجلسات المحجوزة' : 'Booking capacity reached');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expectOneLanguage(tester, app);
  });
}

/// A done session with all the coach may write.
final _done = {
  ...sessionDetailJson('x4'),
  'exerciseLogs': [
    {'id': 'e2', 'sessionId': 'x4', 'createdAt': '2026-11-08T18:30:00', 'exerciseName': 'سكوات', 'orderIndex': 1, 'sets': 3, 'reps': '10,8,8', 'weight': 62.5},
    {
      'id': 'e1',
      'sessionId': 'x4', 'createdAt': '2026-11-08T18:30:00',
      'exerciseName': 'بلانك',
      'orderIndex': 0,
      'sets': 2,
      'reps': '1',
      'measure': 'time',
      'setEntries': [
        {'seconds': 45},
        {'seconds': 90, 'weight': 5, 'note': 'ظهرك مفرود'},
      ],
    },
    {
      'id': 'e3',
      'sessionId': 'x4', 'createdAt': '2026-11-08T18:30:00',
      'exerciseName': 'بنش',
      'orderIndex': 2,
      'sets': 1,
      'reps': '12',
      'notes': '7',
      'setEntries': [
        {'reps': 12, 'weight': 40},
      ],
    },
  ],
  'trainerLog': {'id': 'l1', 'feedback': '1', 'actualVsPlanned': '2', 'exercisesPerformed': '3', 'techniqueNotes': '4', 'areasToImprove': '5', 'nextSessionFocus': '6', 'clientEffortRating': 4},
};

void _detailTests() {
  for (final (what, detail) in [
    ('with all the coach wrote', _done),
    ('with no notes from the coach', {..._done, 'trainerLog': {'id': 'l1'}}),
    ('with nothing recorded', sessionDetailJson('x4')),
    ('already rated', {...sessionDetailJson('x4'), 'memberLog': {'id': 'm1', 'rating': 4}}),
    ('that can still be cancelled', sessionDetailJson('x4', status: 'Confirmed', at: _now.add(const Duration(days: 3)))),
    ('too close to cancel', sessionDetailJson('x4', status: 'Confirmed', at: _now.add(const Duration(hours: 2)))),
  ]) {
    memberTestInBothLanguages('$what is in the member\'s language', (tester, app, isArabic) async {
      await _openSession(tester, app, detail);

      expect(find.byKey(const Key('session_summary_card')), findsOneWidget);
      expectOneLanguage(tester, app);
    });
  }

  memberTest('leads to the member\'s progress and to rating it', (tester, app) async {
    await app.open(tester);
    await _openSession(tester, app, _done);

    await app.tap(tester, find.text('شاهد تقدمك في كل تمرين'));
    expect(app.at, AppRoutes.exerciseProgress);
    await app.go(tester, '/schedule/sessions/x4');
    await app.tap(tester, find.text('أضف تقييمك'));

    expect(app.at, '/schedule/feedback/x4');
  });

  for (final (what, log, shown) in const [
    ('what to fix in the technique', {'id': 'l1', 'techniqueNotes': 'افرد ضهرك'}, 'افرد ضهرك'),
    ('what to work on', {'id': 'l1', 'areasToImprove': 'النفس'}, 'النفس'),
  ]) {
    memberTest('with its exercises also shows $what', (tester, app) async {
      await app.open(tester);

      await _openSession(tester, app, {...sessionDetailJson('s3'), 'trainerLog': log});

      expect(find.byKey(const Key('session_meta_line')), findsOneWidget);
      expect(find.text(shown), findsOneWidget);
    });
  }

  memberTest('with a coach no package names is with the coach the desk gave the member', (tester, app) async {
    final membership = (member()['gymMemberships'] as List).single as Map<String, dynamic>;
    app.server.answers[ApiEndpoints.profile] = {
      ...member(),
      'gymMemberships': [
        {...membership, 'assignedTrainerId': 'trainer-2', 'assignedTrainerName': 'Sara'},
      ],
    };
    await app.open(tester);

    await _openSession(tester, app, {...sessionDetailJson('x4'), 'trainerId': 'trainer-2'});

    expect(find.descendant(of: find.byKey(const Key('session_summary_card')), matching: find.text('Sara')), findsOneWidget);
  });

  memberTest('that did not load can be asked for again', (tester, app) async {
    await app.open(tester);
    app.server.answers[ApiEndpoints.sessionById(const SessionId('x4'))] = _done;
    app.server.refuse(ApiEndpoints.sessionById(const SessionId('x4')), 500);
    await app.go(tester, '/schedule/sessions/x4');
    expect(find.text('تعذر تحميل الحصة'), findsOneWidget);

    app.server.recover(ApiEndpoints.sessionById(const SessionId('x4')));
    await app.tap(tester, find.text('إعادة المحاولة'));

    expect(find.text('سكوات'), findsOneWidget);
  });
}

final _cancel = '${ApiEndpoints.sessionById(const SessionId('b1'))}/cancel';
final _cancelButton = find.text('إلغاء الحجز');
final _yes = find.widgetWithText(FilledButton, 'إلغاء الحجز');

void _cancelTests() {
  // The gym's own rule: at least 6 hours before.
  for (final (hours, allowed) in const [(5, false), (7, true)]) {
    memberTest('$hours hours before the session is ${allowed ? 'offered' : 'not offered'}, on the list and in the session',
        (tester, app) async {
      _hasBooked(app, [_booked('b1', Duration(hours: hours))]);
      await app.open(tester);

      await app.go(tester, AppRoutes.schedule);
      expect(_cancelButton, allowed ? findsOneWidget : findsNothing);

      await _openSession(tester, app, sessionDetailJson('b1', status: 'Confirmed', at: _now.add(Duration(hours: hours))));
      expect(_cancelButton, allowed ? findsOneWidget : findsNothing);
      expect(find.text('لا يمكن إلغاء الحصة إلا قبل 6 ساعة من موعدها'), allowed ? findsNothing : findsOneWidget);
    });
  }

  // The app went on counting the cancelled one, and said there was nothing left to book.
  memberTest('from the list gives the session back to be booked again', (tester, app) async {
    _bookedAllSeven(app);
    await app.open(tester);
    await app.go(tester, AppRoutes.schedule);
    await app.tap(tester, _cancelButton.first);
    _hasBooked(app, [for (var i = 2; i <= 7; i++) _booked('b$i', Duration(days: i))]);

    await app.tap(tester, _yes);

    expect((app.server.sent('POST', _cancel).single as Map)['cancelledBy'], 'user-1');
    expect(find.text('تم إلغاء الحجز'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'احجز جلسة')).onPressed, isNotNull);
  });

  memberTest('from the session goes back to the list, without it', (tester, app) async {
    _hasBooked(app, [_booked('b1', const Duration(days: 3))]);
    await app.open(tester);
    await _openSession(tester, app, sessionDetailJson('b1', status: 'Confirmed', at: _now.add(const Duration(days: 3))));
    await app.tap(tester, _cancelButton);
    _hasBooked(app, []);

    await app.tap(tester, _yes);

    expect(app.server.sent('POST', _cancel), hasLength(1));
    expect(app.at, AppRoutes.schedule);
    expect(find.text('لا توجد جلسات قادمة'), findsOneWidget);
  });
}

void _refusedCancelTests() {
  memberTest('is asked about first: "keep it" sends nothing', (tester, app) async {
    _hasBooked(app, [_booked('b1', const Duration(days: 3))]);
    await app.open(tester);
    await app.go(tester, AppRoutes.schedule);
    await app.tap(tester, _cancelButton);
    await app.tap(tester, find.text('تراجع'));
    await _openSession(tester, app, sessionDetailJson('b1', status: 'Confirmed', at: _now.add(const Duration(days: 3))));
    await app.tap(tester, _cancelButton);
    await app.tap(tester, find.text('تراجع'));

    expect(app.server.sent('POST', _cancel), isEmpty);
  });

  // A session the coach had already changed read "try again", which could never work.
  for (final (why, code, says) in const [
    ('the coach already changed it', 'Scheduling.InvalidStatusTransition', 'تعذر إلغاء الحصة بسبب تغير حالتها'),
    ('the server is in trouble', 'ERROR', 'تعذر إلغاء الحجز، حاول مرة أخرى.'),
  ]) {
    memberTest('refused because $why says so', (tester, app) async {
      _hasBooked(app, [_booked('b1', const Duration(days: 3))]);
      app.server.refuse(_cancel, 400, code);
      await app.open(tester);
      await app.go(tester, AppRoutes.schedule);
      await app.tap(tester, _cancelButton);
      await app.tap(tester, _yes);
      expect(find.text(says), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));

      await _openSession(tester, app, sessionDetailJson('b1', status: 'Confirmed', at: _now.add(const Duration(days: 3))));
      await app.tap(tester, _cancelButton);
      await app.tap(tester, _yes);
      expect(find.text(says), findsOneWidget);
    });
  }
}

void _bookingTests() {
  memberTestInBothLanguages('a week that did not load says so in plain words and can be asked for again', (tester, app, isArabic) async {
    app.server.refuse(ApiEndpoints.weeklyAvailability, 500);
    await app.go(tester, AppRoutes.bookSession);
    expect(find.text(isArabic ? 'تعذر تحميل التقويم' : 'Could not load the schedule'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);

    app.server.recover(ApiEndpoints.weeklyAvailability);
    await app.tap(tester, find.text(isArabic ? 'إعادة المحاولة' : 'Retry'));

    expect(find.text('17:00'), findsOneWidget);
  });

  memberTest('a free time reaches the coach as the member asked for it', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.bookSession);
    await app.tap(tester, find.text('17:00'));
    await app.tap(tester, find.text('90'));
    await app.tap(tester, find.text('متابعة'));
    await tester.enterText(find.byType(TextField), 'ركبتي تعباني');

    await app.tap(tester, find.text('تأكيد'));

    final day = DateTime.now().add(const Duration(days: 2)).toIso8601String().split('T').first;
    final sent = app.server.sent('POST', ApiEndpoints.sessions).single as Map;
    expect((sent['trainerId'], sent['date'], sent['time']), ('trainer-1', day, '17:00:00'));
    expect((sent['durationMinutes'], sent['sessionType'], sent['focus']), (90, 'FollowUp', 'ركبتي تعباني'));
    expect(find.text('تم حجز الجلسة'), findsOneWidget);
  });

  memberTest('a taken time, or any time once the package is used up, opens nothing', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.bookSession);
    await app.tap(tester, find.text('18:00 • محجوز'));
    await app.tap(tester, find.text('19:00 • لي'));
    expect(find.byType(BottomSheet), findsNothing);

    _bookedAllSeven(app);
    await app.restart(tester);
    await app.go(tester, AppRoutes.bookSession);
    await app.tap(tester, find.text('17:00'));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('لا توجد جلسات متبقية في باقتك. لا يمكنك الحجز.'), findsOneWidget);
  });
}
