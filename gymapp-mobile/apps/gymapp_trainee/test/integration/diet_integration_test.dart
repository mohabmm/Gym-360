import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/nutrition/diet/today_meals_card.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/meal_plan_screen.dart';

import 'helpers/test_api_client.dart';

Map<String, dynamic> _meal(String type, String name, double kcal, {String food = 'فول مدمس (Ful medames)'}) => {
      'mealType': type,
      'name': name,
      'description': 'EN $name',
      'foodItems': [
        {'name': food, 'quantity': 150.0, 'unit': 'g', 'calories': kcal, 'protein': 10.0, 'carbs': 20.0, 'fat': 3.0},
        {'name': 'عيش بلدي (Baladi bread (loaf))', 'quantity': 0.5, 'unit': 'pc', 'calories': 105.0},
      ],
      'totalCalories': kcal,
    };

Map<String, dynamic> _today({bool firstDone = false}) => {
      'planId': 'diet-1',
      'planName': 'تخسيس بأكل مصري – بروتين عالي',
      'date': '2026-11-24',
      'targetCalories': 1850.0,
      'targets': {'proteinGrams': 150, 'carbsGrams': 190, 'fatGrams': 50},
      'eatenCalories': firstDone ? 420.0 : 0.0,
      'meals': [
        {'index': 0, 'meal': _meal('Breakfast', 'الفطار: فول وبيض', 420), 'alternative': _meal('Breakfast', 'بديل الفطار: قريش وعيش', 400), 'done': firstDone},
        {'index': 1, 'meal': _meal('Snack', 'سناك: زبادي وبرتقال', 230), 'alternative': null, 'done': false},
      ],
    };

Map<String, dynamic> _plan() => {
      'id': 'diet-1',
      'name': 'تخسيس بأكل مصري – بروتين عالي',
      'description': 'Fat loss on Egyptian food – high protein',
      'dailyCalorieTarget': 1850.00,
      'macroTargets': {'proteinGrams': 150.00, 'carbsGrams': 190.00, 'fatGrams': 50.00},
      'days': [
        for (final day in ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'])
          {
            'dayOfWeek': day,
            'plannedMeals': [_meal('Breakfast', 'الفطار: فول وبيض', 420), _meal('Lunch', 'الغدا: فراخ ورز وسلطة', 650, food: 'فراخ مشوية (Grilled chicken)')],
            'alternatives': [_meal('Breakfast', 'بديل الفطار: قريش وعيش', 400), _meal('Lunch', 'بديل الغدا: كفتة ورز', 640)],
          },
      ],
    };

/// A lunch in the coach's own words: no unit, no calories.
Map<String, dynamic> _written() => {
      'mealType': 'Lunch',
      'name': 'الغدا: طبق كشري صغير',
      'note': 'بعد التمرين بساعة',
      'foodItems': [
        {'name': 'طبق كشري صغير', 'quantity': 1, 'unit': '', 'calories': 0},
      ],
      'totalCalories': 0,
    };

Map<String, dynamic> _writtenToday() => {
      'planId': 'diet-2',
      'planName': 'خطة أكل مخصوصة',
      'date': '2026-12-26',
      'targetCalories': 0,
      'eatenCalories': 0,
      'meals': [
        {'index': 0, 'meal': _written(), 'alternative': null, 'done': false},
      ],
    };

Map<String, dynamic> _writtenPlan() => {
      'id': 'diet-2',
      'name': 'خطة أكل مخصوصة',
      'dailyCalorieTarget': 0,
      'macroTargets': {'proteinGrams': 0, 'carbsGrams': 0, 'fatGrams': 0},
      'days': [
        {'dayOfWeek': 'saturday', 'plannedMeals': [_written()], 'alternatives': []},
      ],
    };

/// Pumps [child] as the home route; a card is placed in a scrolling page, a screen as it is.
Future<TestApiClient> _pump(WidgetTester tester, Widget child,
    {String locale = 'ar', bool isScreen = false, Map<String, dynamic>? today, Map<String, dynamic>? plan, bool planChanged = false}) async {
  final t = buildTestApiClient();
  t.adapter.onGet(ApiEndpoints.myMealsToday, respond: (_) => t.adapter.ok(today ?? _today()));
  t.adapter.onGet(ApiEndpoints.myMealPlan, respond: (_) => t.adapter.ok(plan ?? _plan()));
  t.adapter.onPost(ApiEndpoints.myMealDone(1), respond: (_) => planChanged ? t.adapter.error(409) : t.adapter.ok(_today()));
  t.adapter.onDelete(ApiEndpoints.myMealDone(1), respond: (_) => t.adapter.ok(_today()));
  t.adapter.onDelete(ApiEndpoints.myMealDone(0), respond: (_) => t.adapter.ok(_today()));
  t.adapter.onPost(ApiEndpoints.myMealDone(0), respond: (_) => t.adapter.ok(_today(firstDone: true)));
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => isScreen ? child : Scaffold(body: SingleChildScrollView(child: child))),
    GoRoute(path: AppRoutes.mealPlan, builder: (_, __) => const MealPlanScreen()),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    child: MaterialApp.router(
      routerConfig: router,
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
  return t;
}

void main() {
  testWidgets('home card: today\'s meals, one tap logs the meal and the count moves', (tester) async {
    final t = await _pump(tester, const TodayMealsCard());

    expect(find.text('أكل النهارده'), findsOneWidget);
    expect(find.text('0 من وجبتين · 0 من 1850 سعرة'), findsOneWidget);
    expect(find.text('الكابتن بيتابع معاك في الحصة الجاية'), findsOneWidget, reason: 'the diet leads back to the sessions');

    await tester.tap(find.byKey(const Key('today-meal-ate-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أكلتها ✓').last);
    await tester.pumpAndSettle();

    final post = t.adapter.recorded.lastWhere((r) => r.method == 'POST');
    expect(post.path, ApiEndpoints.myMealDone(0));
    expect(post.bodyAsMap, {'alternative': false, 'planId': 'diet-1'});
  });

  testWidgets('the swap can be ticked instead of the meal', (tester) async {
    final t = await _pump(tester, const TodayMealsCard());

    await tester.tap(find.byKey(const Key('today-meal-ate-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('أكلت البديل'));
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.lastWhere((r) => r.method == 'POST').bodyAsMap, {'alternative': true, 'planId': 'diet-1'});
  });

  testWidgets('a meal with no swap is ticked in one tap, and the tick can be taken back', (tester) async {
    final t = await _pump(tester, const TodayMealsCard());

    await tester.tap(find.byKey(const Key('today-meal-ate-1')));
    await tester.pumpAndSettle();
    expect(t.adapter.recorded.lastWhere((r) => r.method == 'POST').path, ApiEndpoints.myMealDone(1));

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(t.adapter.recorded.lastWhere((r) => r.method == 'DELETE').path, ApiEndpoints.myMealDone(1));
  });

  testWidgets('two quick taps log the meal once, and the undo goes away by itself', (tester) async {
    final t = await _pump(tester, const TodayMealsCard());

    await tester.tap(find.byKey(const Key('today-meal-ate-1')));
    await tester.tap(find.byKey(const Key('today-meal-ate-1')));
    await tester.pumpAndSettle();
    expect(t.adapter.recorded.where((r) => r.method == 'POST'), hasLength(1));

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('تراجع'), findsNothing, reason: 'tomorrow it would take back another meal');
  });

  testWidgets('a plan the coach changed meanwhile: the member is told and today is loaded again', (tester) async {
    final t = await _pump(tester, const TodayMealsCard(), planChanged: true);
    final loads = t.adapter.recorded.where((r) => r.path == ApiEndpoints.myMealsToday).length;

    await tester.tap(find.byKey(const Key('today-meal-ate-1')));
    await tester.pumpAndSettle();

    expect(find.text('الكابتن عدّل الخطة، راجع وجباتك وعلّم تاني'), findsOneWidget);
    expect(t.adapter.recorded.where((r) => r.path == ApiEndpoints.myMealsToday).length, loads + 1);
  });

  testWidgets('an eaten meal can be unticked later from its check mark', (tester) async {
    final t = await _pump(tester, const TodayMealsCard(), today: _today(firstDone: true));

    await tester.tap(find.byKey(const Key('today-meal-undo-0')));
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.lastWhere((r) => r.method == 'DELETE').path, ApiEndpoints.myMealDone(0));
  });

  testWidgets('a plan written without calories shows meals only, with the note and the coach\'s words', (tester) async {
    await _pump(tester, const TodayMealsCard(), today: _writtenToday());

    expect(find.text('0 من وجبة واحدة'), findsOneWidget);
    expect(find.text('غدا · بعد التمرين بساعة'), findsOneWidget);
    expect(find.textContaining('سعرة'), findsNothing);

    await _pump(tester, const MealPlanScreen(), isScreen: true, plan: _writtenPlan());
    expect(find.text('طبق كشري صغير'), findsOneWidget);
    expect(find.text('بعد التمرين بساعة'), findsOneWidget);
    expect(find.text('السبت'), findsOneWidget, reason: 'the days differ, so the member picks one');
    expect(find.textContaining('سعرة'), findsNothing);
  });

  testWidgets('no diet yet: the card is not shown', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.myMealsToday, respond: (_) => t.adapter.ok(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
      child: const MaterialApp(home: Scaffold(body: TodayMealsCard())),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('today-meals-card')), findsNothing);
  });

  testWidgets('diet screen: target, macros, foods with portions and the swap', (tester) async {
    await _pump(tester, const MealPlanScreen(), locale: 'en', isScreen: true);

    expect(find.text('Daily target: 1850 kcal'), findsOneWidget);
    expect(find.text('Protein 150 g'), findsOneWidget);
    expect(find.text('Every day'), findsOneWidget, reason: 'the same meals all week: no day to pick');
    expect(find.text('EN الفطار: فول وبيض'), findsOneWidget);
    expect(find.text('Ful medames'), findsWidgets);
    expect(find.text('150 g'), findsWidgets);
    expect(find.text('× ½'), findsWidgets);
    expect(find.textContaining('Swap: EN بديل الغدا'), findsOneWidget);
  });
}
