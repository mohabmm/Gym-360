import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/contact_buttons.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';

const _finished = {
  'packageId': 'pkg-9',
  'memberId': kMemberId,
  'memberName': 'منى علي',
  'memberPhone': '01001234567',
  'trainerId': kCoachId,
  'trainerName': 'عمر سعيد',
  'packageName': 'باقة 12 حصة',
  'totalSessions': 12,
  'finishedAt': '2026-12-24T10:00:00Z',
  'daysSinceFinished': 3,
};

void _finishedList(DeskApp app) {
  final api = app.server.api.adapter;
  api.instead(ApiEndpoints.finishedPackages).get([_finished]);
}

void main() {
  useDeskPhone();

  // X-10: a member whose paid package was used up was on no list, so nobody called them.
  testWidgets('who finished a paid package without a new one is on the home page, with call and WhatsApp', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    _finishedList(app);
    app.state.invalidate(finishedPackagesProvider);
    await tester.pumpAndSettle();

    await app.tapText('خلصوا ومجددوش');

    expect(app.address, RoutePaths.ptFinished);
    expect(find.text('منى علي'), findsOneWidget);
    expect(find.textContaining('من 3 أيام'), findsOneWidget);
    expect(find.text('اتصال'), findsOneWidget);
    expect(find.text('واتساب'), findsOneWidget);

    await app.tap(find.byKey(const ValueKey('sell-to-$kMemberId')));
    expect(app.address, RoutePaths.assignPackage, reason: 'the next package, with the member picked');
    await app.back();

    await app.tapText('منى علي');
    expect(app.address, '/members/$kMemberId');
    await app.close();
  });

  // D-28: the finished trials list had a name and no way to reach the person.
  testWidgets('a finished trial has the same call and WhatsApp buttons', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    final api = app.server.api.adapter;
    api.instead(ApiEndpoints.trialsNotConverted).get([
          {'packageId': 't', 'memberId': kMemberId, 'memberName': 'منى', 'memberPhone': '0100', 'trainerName': 'عمر', 'finishedAt': '2026-12-20T10:00:00Z'},
        ]);
    await app.push(RoutePaths.ptTrials);
    expect(find.text('واتساب'), findsOneWidget);
    await app.close();
  });
  _requestTests();

  test('the WhatsApp link takes a local number', () {
    expect(whatsAppUri('0100 123 4567').toString(), 'https://wa.me/201001234567');
  });

  // D-37: "7 days" went back to this hour a week ago, so it held 8 days, the first and last in part.
  test('7 days are today and the six before it, from midnight', () {
    expect(ptPeriodStart(7, DateTime(2026, 12, 28, 15, 30)), DateTime(2026, 12, 22));
    expect(ptPeriodStart(ptToday, DateTime(2026, 12, 28, 15, 30)), DateTime(2026, 12, 28));
  });
}

void _requestTests() {
  // D-26: the desk read what somebody wanted, then looked them up and picked it all again.
  testWidgets('«بيع» on a request opens the sale with the person already picked', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.ptInterests);
    await app.tap(find.byKey(const ValueKey('sell-lead-1')));
    expect(app.address, RoutePaths.assignPackage);
    expect(find.textContaining('منى'), findsWidgets);
    await app.close();
  });

  // D-34.
  testWidgets('closing a request asks first', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.ptInterests);
    await app.tap(find.byType(PopupMenuButton<String>));
    await app.tapText('إغلاق الطلب');
    await app.tapText('رجوع');
    expect(app.server.writes, isEmpty);
    await app.close();
  });
}
