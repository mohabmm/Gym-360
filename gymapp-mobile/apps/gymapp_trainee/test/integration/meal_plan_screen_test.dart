import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/nutrition/diet/diet_providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/meal_plan_screen.dart';

import 'helpers/diet_day.dart';

const _days = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
final _today = DateTime.now().weekday % 7;
final _tomorrow = (_today + 1) % 7;

/// A lunch in the coach's own words: no unit, no calories, no target.
DietDay _written() => DietDay([
      (
        {
          'mealType': 'Lunch',
          'name': 'الغدا: طبق كشري صغير',
          'note': 'بعد التمرين بساعة',
          'foodItems': [
            {'name': 'كشري من غير دقة', 'quantity': 1, 'unit': '', 'calories': 0},
          ],
          'totalCalories': 0,
        },
        null,
      ),
    ], target: 0);

Future<void> _open(WidgetTester tester, DietDay day, {Map<String, dynamic>? plan, String locale = 'ar', Size size = const Size(400, 1600), double text = 1}) async {
  day.api.adapter.onGet(ApiEndpoints.myMealPlan, respond: (_) => day.api.adapter.ok(plan ?? day.plan()));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(day.api.apiClient)],
    child: MaterialApp(
      home: MediaQuery.withClampedTextScaling(minScaleFactor: text, child: const MealPlanScreen()),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.tap(what);
  await tester.pumpAndSettle();
}

Finder _circle(int index, {bool eaten = false}) => find.byKey(Key('plan-meal-${eaten ? 'undo' : 'ate'}-$index'));

Future<void> _showsThePlan(WidgetTester tester) async {
  await _open(tester, DietDay.three(), locale: 'en');
  expect(find.text('Fat loss on Egyptian food'), findsOneWidget);
  expect(find.text('1800 kcal'), findsOneWidget);
  expect(find.text('140 g'), findsOneWidget);
  expect(find.text('The same meals every day'), findsOneWidget);
  expect(find.text('Ful medames'), findsNWidgets(3));
  expect(find.text('× ½'), findsNWidgets(3));
  await _tap(tester, find.textContaining('Swap: '));
  expect(find.text('Ful medames'), findsNWidgets(4), reason: 'the swap opens under its arrow');
}

Future<void> _ticksFromThePlan(WidgetTester tester) async {
  final day = DietDay.three();
  await _open(tester, day);
  await _tap(tester, _circle(0));
  expect(find.text('اتسجلت، بالهنا والشفا'), findsOneWidget);
  await _tap(tester, _circle(0, eaten: true));
  expect(_circle(0), findsOneWidget, reason: 'taken back from the same circle');

  await _tap(tester, find.text('البديل: كفتة ورز وسلطة'));
  await _tap(tester, find.byKey(const Key('plan-meal-swap-1')));
  expect(day.meals[1]['ateAlternative'], isTrue);
  expect(find.text('بديل الغدا · 851 سعرة'), findsOneWidget, reason: 'the card shows what was eaten');
  expect(find.text('الوجبة: فراخ ورز وسلطة'), findsOneWidget);
  expect(find.byKey(const Key('plan-meal-swap-1')), findsNothing);
  expect(day.sent, hasLength(3));
}

Future<void> _ticksTodayOnly(WidgetTester tester) async {
  await _open(tester, DietDay.three());
  await _tap(tester, find.byKey(Key('week-day-$_tomorrow')));
  expect(_circle(0), findsNothing);
  await _tap(tester, find.byKey(Key('week-day-$_today')));
  expect(_circle(0), findsOneWidget);
}

Future<void> _reloadsAChangedPlan(WidgetTester tester) async {
  final day = DietDay.three()..planChanged = true;
  await _open(tester, day, plan: day.plan(id: 'old-plan'));
  expect(_circle(0), findsNothing, reason: 'the ticks are of another plan');
  await tester.pump(const Duration(milliseconds: 100));
  final loads = day.api.adapter.recorded.where((r) => r.path == ApiEndpoints.myMealPlan).length;
  expect(loads, greaterThan(1));
}

Future<void> _reloadsAnOldToday(WidgetTester tester) async {
  final day = DietDay.three();
  final container = ProviderContainer(overrides: [apiClientProvider.overrideWithValue(day.api.apiClient)]);
  addTearDown(container.dispose);
  final home = container.listen(todayMealsProvider, (_, __) {});
  await tester.pump(const Duration(milliseconds: 100));
  expect(home.read().value?.planId, 'diet-1');
  day.planId = 'diet-2';
  day.api.adapter.onGet(ApiEndpoints.myMealPlan, respond: (_) => day.api.adapter.ok(day.plan(id: 'diet-2')));
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const MaterialApp(home: MealPlanScreen())));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pumpAndSettle();
  expect(_circle(0), findsOneWidget, reason: "home still had the last plan's meals");
}

Future<void> _opensOnADayWithMeals(WidgetTester tester) async {
  final day = _written();
  await _open(tester, day, plan: day.plan(onDays: [_days[_tomorrow]]));
  expect(find.text('كشري من غير دقة'), findsOneWidget);
  expect(find.text('الكابتن: بعد التمرين بساعة'), findsOneWidget);
  expect(find.textContaining('سعرة'), findsNothing);
  await _tap(tester, find.byKey(Key('week-day-$_today')));
  expect(find.text('مفيش وجبات مكتوبة لليوم ده'), findsOneWidget);
}

void main() {
  testWidgets('the target, macros, foods with their amounts, and the swap under an arrow', _showsThePlan);
  testWidgets("today's meals are ticked, swapped and taken back from the plan", _ticksFromThePlan);
  testWidgets('another day of the week has nothing to tick', _ticksTodayOnly);
  testWidgets('a plan the coach changed is loaded again', _reloadsAChangedPlan);
  testWidgets("today's meals from the last plan are loaded again", _reloadsAnOldToday);
  testWidgets('a plan without meals today opens on the next day that has some', _opensOnADayWithMeals);
  for (final (size, text) in const [(Size(320, 640), 1.3), (Size(360, 800), 1.6), (Size(800, 1200), 1.0)]) {
    testWidgets('fits ${size.width.toInt()} wide, text ×$text', (tester) async {
      await _open(tester, DietDay.three(), size: size, text: text);
      expect(tester.takeException(), isNull);
    });
  }
}
