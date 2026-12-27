import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainee/features/home/presentation/screens/home_screen.dart';
import 'package:gymapp_trainee/features/nutrition/diet/diet_providers.dart';
import 'package:gymapp_trainee/features/plan/data/my_plan_view.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';
import '../plan/plan_fixtures.dart';
import 'journey_fixtures.dart';

const _diet = TodayMealsModel(
  planId: 'diet-1',
  planName: 'Cut',
  targetCalories: 1800,
  meals: [TodayMealModel(index: 0, meal: DietMealModel(mealType: 'Lunch', name: 'Koshary'))],
);

/// Everything the gym could switch on for home, so a missing card is the flag's doing.
FakeFlags _flags({Set<String> on = const {}, Set<String> off = const {}}) => FakeFlags(FeatureFlags(
      values: {for (final k in {...FeatureFlagKeys.ptModuleDefaults, ...on}) k: !off.contains(k)},
      preset: 'pt_module',
      origin: FeatureFlagsOrigin.server,
    ));

/// Home of a paying PT member whose coach gave a plan and a diet, all of it on one tall screen.
Future<void> _show(WidgetTester tester, {FakeFlags? flags, List<Override> more = const []}) =>
    PhoneScene(const HomeScreen(), textScale: 1, overrides: [
      ...ptMember(runningPackage),
      authProvider.overrideWith(SignedInMember.new),
      gymBrandingProvider.overrideWith((ref) async => null),
      unreadNotificationCountProvider.overrideWith((ref) async => 0),
      myPlanProvider.overrideWith((ref) async => MyPlanView.build(myPlan())),
      todayMealsProvider.overrideWith((ref) async => _diet),
      if (flags != null) featureFlagServiceProvider.overrideWithValue(flags),
      ...more,
    ]).show(tester, const Phone('tall', Size(400, 4000)));

void main() {
  testWidgets('a PT member opens on their balance, the session to confirm, the plan and the last session', (tester) async {
    await _show(tester);

    expect(find.text(longNamedMember.firstName), findsOneWidget);
    expectTexts(['باقي 8 من 12 حصة', 'أكّد حصصك']);
    expectKeys(['journey_hero', 'plan-today-card', 'latest_session_card', 'next_milestone_card']);
  });

  testWidgets('nothing on home starts, logs or books a session without the coach', (tester) async {
    await _show(tester);

    for (final alone in ['ابدأ التمرين', 'سجّل تمرين', 'احجز حصة', 'Start workout']) {
      expect(find.text(alone), findsNothing, reason: alone);
    }
  });

  testWidgets('a gym whose coaches keep plans to themselves shows the member no plan', (tester) async {
    await _show(tester, flags: _flags(off: {FeatureFlagKeys.ptPlanAssignment}));

    expectNoKeys(['plan-today-card']);
    expectKeys(['journey_hero']);
  });

  for (final (what, on, shown) in const [('on', {FeatureFlagKeys.nutrition}, findsOneWidget), ('off', <String>{}, findsNothing)]) {
    testWidgets("today's meals are on home with food $what in the gym", (tester) async {
      await _show(tester, flags: _flags(on: on));

      expect(find.text('Koshary'), shown);
    });
  }

  testWidgets('pulling down loads the sessions again', (tester) async {
    var asked = 0;
    await _show(tester, more: [
      mySessionsAllProvider.overrideWith((ref) async {
        asked++;
        return fiveLoggedSessions();
      }),
    ]);
    expect(asked, 1);

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 1800), 2000);
    await tester.pumpAndSettle();

    expect(asked, 2);
  });
}
