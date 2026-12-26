import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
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

Map<String, dynamic> _writtenPlan() => {
      'id': 'diet-2',
      'name': 'خطة أكل مخصوصة',
      'dailyCalorieTarget': 0,
      'macroTargets': {'proteinGrams': 0, 'carbsGrams': 0, 'fatGrams': 0},
      'days': [
        {'dayOfWeek': 'saturday', 'plannedMeals': [_written()], 'alternatives': []},
      ],
    };

Future<void> _pump(WidgetTester tester, Map<String, dynamic> plan, {String locale = 'ar'}) async {
  final t = buildTestApiClient();
  t.adapter.onGet(ApiEndpoints.myMealPlan, respond: (_) => t.adapter.ok(plan));
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    child: MaterialApp(
      home: const MealPlanScreen(),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a plan written without calories: the full plan shows the note and the coach\'s words', (tester) async {
    await _pump(tester, _writtenPlan());
    expect(find.text('طبق كشري صغير'), findsOneWidget);
    expect(find.text('بعد التمرين بساعة'), findsOneWidget);
    expect(find.text('السبت'), findsOneWidget, reason: 'the days differ, so the member picks one');
    expect(find.textContaining('سعرة'), findsNothing);
  });

  testWidgets('diet screen: target, macros, foods with portions and the swap', (tester) async {
    await _pump(tester, _plan(), locale: 'en');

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
