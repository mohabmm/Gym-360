import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../features/plan/plan_fixtures.dart';
import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('days and times are the gym\'s, not the server\'s', _timeTests);
  group('checking in', _checkInTests);
  group('the plan', _planTests);
  group('the leaderboard', _leaderboardTests);
}

final _history = ApiEndpoints.myCheckInHistory(const GymId('gym-1'));

void _timeTests() {
  // 22:30 in world time is after midnight in Cairo. The server sends world time.
  const night = '2026-12-20T22:30:00Z';
  final at = DateTime.parse(night).toLocal();
  String two(int n) => '$n'.padLeft(2, '0');

  memberTest('of a check-in, a payment and an announcement', (tester, app) async {
    app.server.answers
      ..[_history] = [
        {...Samples.checkIn(), 'checkedInAt': night, 'method': 'QR'},
      ]
      ..[ApiEndpoints.myPayments] = {
        'items': [
          {...paymentJson(), 'paidAt': night},
        ],
      }
      ..[ApiEndpoints.gymAnnouncements(const GymId('gym-1'))] = {
        'items': [
          {...Samples.announcement(), 'publishedAt': night},
        ],
      };
    await app.open(tester);

    await app.go(tester, AppRoutes.checkin);
    expect(find.text('${at.day}/${at.month}/${at.year}'), findsOneWidget);
    expect(find.text('${two(at.hour)}:${two(at.minute)} • رمز QR'), findsOneWidget);
    await app.go(tester, AppRoutes.membership);
    expect(find.textContaining('${two(at.day)}/12/2026'), findsOneWidget);
    await app.go(tester, AppRoutes.announcements);
    expect(find.textContaining(RegExp('0?${at.day}([/ ])')), findsOneWidget);
  });
}

void _checkInTests() {
  memberTest('shows the code of this gym\'s membership, not of another gym\'s', (tester, app) async {
    final here = (member()['gymMemberships'] as List).single as Map<String, dynamic>;
    app.server.answers[ApiEndpoints.profile] = {
      ...member(),
      'memberNumber': 'old',
      'gymMemberships': [
        {...here, 'gymId': 'gym-0', 'memberNumber': '999'},
        {...here, 'memberNumber': '100245'},
      ],
    };
    await app.open(tester);
    await app.go(tester, AppRoutes.checkin);

    expect(find.text('100245'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  // The title stood over nothing.
  memberTest('visits that could not be read say so and can be asked for again', (tester, app) async {
    app.server.answers[_history] = [
      {...Samples.checkIn(), 'method': 'Manual'},
    ];
    app.server.refuse(_history, 500);
    await app.open(tester);
    await app.go(tester, AppRoutes.checkin);
    expect(find.text('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);

    app.server.recover(_history);
    await app.tap(tester, find.text('إعادة المحاولة'));

    expect(find.textContaining('يدوي'), findsOneWidget);
  });
}

void _planTests() {
  const saved = 'آخر نسخة محفوظة من خطتك';

  memberTest('opens in the gym\'s basement with no signal, as a saved copy', (tester, app) async {
    await app.open(tester);
    app.server.refuse(ApiEndpoints.myPlan, 503);

    await app.restart(tester);
    expect(find.byKey(const Key('plan-today-card')), findsOneWidget);
    expect(find.textContaining(saved), findsWidgets);
    await app.go(tester, PlanRoutes.plan);

    expect(find.text('اليوم أ'), findsWidgets);
  });

  memberTest('with every session done says it is finished and offers no next one', (tester, app) async {
    app.server.answers[ApiEndpoints.myPlan] = myPlanJson(nextDayKey: null, lastDoneIndex: 3);
    await app.open(tester);

    expect(find.text('خطتك مع الكابتن'), findsOneWidget);
    expect(find.byKey(const Key('plan-see-exercises')), findsNothing);
  });

  memberTest('on the plan page the card of the next session opens its exercises, not the same page again', (tester, app) async {
    await app.open(tester);
    await app.go(tester, PlanRoutes.plan);

    await app.tap(tester, find.descendant(of: find.byKey(const Key('plan-today-card')), matching: find.text('فول بادي للمبتدئين')));

    expect(app.at, '/plan/day/w1a');
  });

  memberTest('on the plan page a finished plan has no arrow to nowhere', (tester, app) async {
    app.server.answers[ApiEndpoints.myPlan] = myPlanJson(nextDayKey: null, lastDoneIndex: 3);
    await app.open(tester);
    await app.go(tester, PlanRoutes.plan);

    expect(find.descendant(of: find.byKey(const Key('plan-today-card')), matching: find.byIcon(Icons.chevron_right)), findsNothing);
  });

  memberTest('the next day opens from home, with how long it takes', (tester, app) async {
    await app.open(tester);
    // Two sets of 40 s and one hold of 30 s, with their rests: a little over 4 minutes.
    expect(find.descendant(of: find.byKey(const Key('plan-today-card')), matching: find.textContaining('5 دقايق')), findsOneWidget);

    await app.tap(tester, find.byKey(const Key('plan-see-exercises')));

    expect(app.at, '/plan/day/w1a');
    expect(find.text('سكوات'), findsOneWidget);
  });
}

void _leaderboardTests() {
  memberTest('another tab asks for that list and counts in its own words', (tester, app) async {
    Map<String, dynamic> board(String type, double score) => {
          'type': type,
          'period': 'monthly',
          'entries': [
            for (var i = 1; i <= 4; i++) {'position': i, 'memberId': 'm$i', 'memberName': 'عضو $i', 'score': score},
          ],
          'myPosition': {'position': 2, 'memberId': 'user-1', 'memberName': 'Mona', 'score': score},
        };
    app.server.answers
      ..[ApiEndpoints.leaderboardByType(const LeaderboardType('attendance'))] = board('attendance', 3)
      ..[ApiEndpoints.leaderboardByType(const LeaderboardType('weightloss'))] = board('weightloss', 2.5)
      ..[ApiEndpoints.leaderboardByType(const LeaderboardType('consistency'))] = board('consistency', 80);
    await app.open(tester);
    await app.go(tester, AppRoutes.leaderboard);
    expect(find.text('3 حصص'), findsNWidgets(5));
    expect(find.byIcon(Icons.emoji_events), findsNWidgets(3), reason: 'the first three have a cup');
    expect(find.text('#4'), findsOneWidget);

    await app.tap(tester, find.text('فقدان الوزن'));
    expect(find.text('نزل 2.5%'), findsNWidgets(5));
    await app.tap(tester, find.text('الالتزام'));
    expect(find.text('80%'), findsNWidgets(5));
  });
}
