import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/plan/data/my_plan_view.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/plan/presentation/my_plan_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_day_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_today_card.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/exercise_progress_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_dashboard_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/session_progress_screen.dart';

import '../features/plan/plan_fixtures.dart';
import 'member_fixtures.dart';
import 'phone_harness.dart';

final _plan = myPlanProvider.overrideWith((ref) async => MyPlanView.build(myPlan()));

void main() {
  onEveryPhone('My plan fits with large text', (tester, phone) async {
    await PhoneScene(const MyPlanScreen(), overrides: [_plan]).show(tester, phone);

    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('a plan day fits with large text', (tester, phone) async {
    await PhoneScene(const PlanDayScreen(dayKey: 'w1a'), overrides: [_plan]).show(tester, phone);

    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('the plan card on home fits with large text', (tester, phone) async {
    const card = Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(12), child: PlanTodayCard()));
    await PhoneScene(card, overrides: [_plan]).show(tester, phone);

    expectFits(tester);
  });

  onEveryPhone('My training fits with large text', (tester, phone) async {
    await PhoneScene(const ExerciseProgressScreen(), overrides: ptMember(longNamesPackage)).show(tester, phone);

    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('a session recap fits with large text', (tester, phone) async {
    await PhoneScene(const SessionProgressScreen(sessionId: 's3'), overrides: ptMember(longNamesPackage)).show(tester, phone);

    await scrollThrough(tester);
    expectFits(tester);
  });

  onEveryPhone('the Progress tab fits with large text, in dark mode', (tester, phone) async {
    final scene = PhoneScene(const ProgressDashboardScreen(), overrides: ptMember(longNamesPackage), brightness: Brightness.dark);
    await scene.show(tester, phone);

    expect(find.byKey(const Key('progress_tab_overview')), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });
}
