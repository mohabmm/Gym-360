import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../integration/helpers/test_api_client.dart';

/// The home page of a gym with the numbers module on (not the personal-training one).
const _numbersOn = {...everyDeskFeature, FeatureFlagKeys.analytics};

String? _card(WidgetTester tester, String label) =>
    tester.widgetList<StatCard>(find.byType(StatCard)).where((card) => card.label == label).firstOrNull?.value;

void main() {
  useDeskPhone();
  _busyHours();

  testWidgets("the owner sees the gym's members, today's visits and this month's money, added up by the server", (tester) async {
    final app = DeskApp(tester, role: 'owner', features: _numbersOn);
    await app.open();

    expect(find.text('جيم التجمع'), findsOneWidget);
    expect((_card(tester, 'الأعضاء'), _card(tester, 'حضور اليوم'), _card(tester, 'ايراد الشهر')), ('418', '57', '182,500 ج.م'));
    final asked = app.server.api.requestWhere(path: ApiEndpoints.revenue);
    final now = DateTime.now();
    String day(DateTime d) => d.toIso8601String().split('T').first;
    expect((asked.q('from'), asked.q('to')), (day(DateTime(now.year, now.month)), day(now)));
    await app.close();
  });

  // A month whose money did not load, or could not be read, was shown as "0 ج.م".
  testWidgets('money that did not load is a dash, not zero pounds, and the rest still shows', (tester) async {
    final app = DeskApp(tester, role: 'owner', features: _numbersOn)..server.refusesGet(ApiEndpoints.revenue, 500, 'SERVER_ERROR');
    app.server.refusesGet(ApiEndpoints.payments, 500, 'SERVER_ERROR');
    await app.open();

    expect((_card(tester, 'ايراد الشهر'), _card(tester, 'حضور اليوم')), ('—', '57'));
    await app.close();
  });

  testWidgets('a gym without the money module shows no money and asks for none; reception never sees it', (tester) async {
    for (final (role, features) in [
      ('owner', _numbersOn.difference({FeatureFlagKeys.gymFinance})),
      ('receptionist', _numbersOn),
    ]) {
      final app = DeskApp(tester, role: role, features: features);
      await app.open();

      expect(_card(tester, 'حضور اليوم'), '57', reason: role);
      expect(_card(tester, 'ايراد الشهر'), isNull, reason: role);
      expect(app.server.reads, isNot(contains(ApiEndpoints.revenue)), reason: role);
      await app.close();
    }
  });

  testWidgets('numbers that did not load say so, and "try again" brings them', (tester) async {
    final app = DeskApp(tester, role: 'owner', features: _numbersOn)
      ..server.refusesGet(ApiEndpoints.gymAnalyticsByGym(kGym), 500, 'SERVER_ERROR');
    await app.open();
    expect(find.text('خطأ في تحميل البيانات'), findsOneWidget);

    app.server.api.adapter.instead(ApiEndpoints.gymAnalyticsByGym(kGym)).get({'totalMembers': 3, 'checkInsToday': 1});
    await app.retry();
    expect(_card(tester, 'الأعضاء'), '3');
    await app.close();
  });

  testWidgets('the kiosk button is there only for a gym that takes attendance', (tester) async {
    final without = DeskApp(tester, features: _numbersOn.difference({FeatureFlagKeys.gymAttendance}));
    await without.open();
    expect(find.byTooltip('وضع الكيوسك'), findsNothing, reason: 'it only led back to this page');
    await without.close();

    final app = DeskApp(tester, features: _numbersOn);
    await app.open();
    await app.tap(find.byTooltip('الإعلانات'));
    expect(app.address, RoutePaths.announcements);
    await app.close();
  });
}

void _busyHours() {
  testWidgets('the busy hours show with the plan that has them, and a refusal does not take the page down', (tester) async {
    final app = DeskApp(tester, role: 'owner', features: _numbersOn);
    app.server.answersGet(ApiEndpoints.gymPeakHoursByGym(kGym), {
      'buckets': [
        {'dayOfWeek': 6, 'hour': 1, 'count': 40},
        {'dayOfWeek': 0, 'hour': 18, 'count': 10},
      ],
    });
    await app.open();
    expect(find.text('أوقات الذروة'), findsOneWidget);
    double shade(int day, int hour) =>
        ((tester.widget<Container>(find.byKey(ValueKey((day, hour)))).decoration! as BoxDecoration).color!).a;
    expect(shade(6, 1), 1, reason: 'one after midnight on Saturday is the busiest hour; it used to have no square');
    expect(shade(0, 18), closeTo(0.25, 0.01));
    expect(tester.getTopLeft(find.byKey(const ValueKey((6, 18)))).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey((0, 18)))).dy),
        reason: 'the week starts on Saturday');
    await app.close();

    final refused = DeskApp(tester, role: 'owner', features: _numbersOn)
      ..server.refusesGet(ApiEndpoints.gymPeakHoursByGym(kGym), 403, 'PLAN.FEATURE_NOT_AVAILABLE');
    await refused.open();
    expect(find.text('أوقات الذروة'), findsNothing);
    expect(_card(tester, 'حضور اليوم'), '57');
    await refused.close();
  });
}
