import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/presentation/no_plan_clients_card.dart';

CoachPlanOverview _overview(List<CoachClientPlan> clients) => CoachPlanOverview(clients: clients);

Future<void> _pump(WidgetTester tester, CoachPlanOverview overview, {String locale = 'ar'}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [coachPlanOverviewProvider.overrideWith((ref) async => overview)],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Scaffold(body: NoPlanClientsCard()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Arabic: counts the clients the coach has not given a plan yet', (tester) async {
    await _pump(
        tester,
        _overview(const [
          CoachClientPlan(traineeId: 'new-1'),
          CoachClientPlan(traineeId: 'new-2'),
          CoachClientPlan(traineeId: 'with-plan', planId: 'p1'),
        ]));

    expect(find.byKey(const ValueKey('no-plan-clients-card')), findsOneWidget);
    expect(find.text('2 عملاء من غير خطة'), findsOneWidget);
  });

  testWidgets('English: one client', (tester) async {
    await _pump(tester, _overview(const [CoachClientPlan(traineeId: 'new-1')]), locale: 'en');

    expect(find.text('1 client without a plan'), findsOneWidget);
  });

  testWidgets('shows nothing when every client has a plan', (tester) async {
    await _pump(tester, _overview(const [CoachClientPlan(traineeId: 'with-plan', planId: 'p1')]));

    expect(find.byKey(const ValueKey('no-plan-clients-card')), findsNothing);
  });

  test('withoutPlan keeps only clients with no plan', () {
    final overview = _overview(const [
      CoachClientPlan(traineeId: 'a'),
      CoachClientPlan(traineeId: 'b', planId: 'p'),
    ]);
    expect(overview.withoutPlan.map((c) => c.traineeId), ['a']);
  });
}
