import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';

import 'helpers/test_api_client.dart';

late TestApiClient t;

Map<String, dynamic> _meal(String name, double kcal) => {
      'mealType': 'Breakfast',
      'name': name,
      'description': 'EN $name',
      'foodItems': [
        {'name': 'فول مدمس (Ful medames)', 'quantity': 150.0, 'unit': 'g', 'calories': kcal},
      ],
      'totalCalories': kcal,
    };

Map<String, dynamic> _diet(String key, String nameAr, String? goal) => {
      'key': key,
      'name': 'EN $key',
      'nameAr': nameAr,
      'description': 'desc',
      'descriptionAr': 'وصف',
      'goal': goal,
      'mealsPerDay': 5,
    };

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(1200, 2800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: child),
    ),
  ));
  await tester.pumpAndSettle();
}

void _givingADietTests() {
  testWidgets('prefilled calculator → target → the goal\'s diet → give: the scaled target is sent', (tester) async {
    await _pump(tester, const DietBuilderScreen(
      clientId: 'client-1',
      prefill: DietPrefill(sex: DietSex.female, age: 28, weightKg: 72, goal: DietGoal.fatLoss),
    ));

    expect(find.widgetWithText(TextField, '28'), findsOneWidget, reason: 'age from the profile');
    expect(find.widgetWithText(TextField, '72'), findsOneWidget, reason: 'weight from the last measurement');
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pumpAndSettle();

    final calc = t.adapter.recorded.lastWhere((r) => r.path == ApiEndpoints.calorieTarget).bodyAsMap!;
    expect(calc, {'sex': 'Female', 'age': 28, 'heightCm': 165.0, 'weightKg': 72.0, 'activity': 'Light', 'goal': 'FatLoss'});
    expect(find.text('الهدف اليومي: 1600 سعرة'), findsOneWidget);
    expect(find.textContaining('الحرق وقت الراحة 1450'), findsOneWidget);

    await tester.tap(find.byKey(const Key('diet-fat_loss_high_protein')));
    await tester.pumpAndSettle();
    expect(find.textContaining('شكل يوم في الخطة'), findsOneWidget);
    expect(find.textContaining('فول مدمس 150 جم'), findsOneWidget);

    await tester.tap(find.byKey(const Key('diet-give')));
    await tester.pumpAndSettle();

    final give = t.adapter.recorded.lastWhere((r) => r.path == ApiEndpoints.clientDiet('client-1') && r.method == 'POST').bodyAsMap!;
    expect(give['dietKey'], 'fat_loss_high_protein');
    expect(give['target'], {'calories': 1600, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45});
  });

  testWidgets('numbers typed on an Arabic keyboard (٠-٩) are taken and sent as numbers', (tester) async {
    await _pump(tester, const DietBuilderScreen(clientId: 'client-1', prefill: DietPrefill(sex: DietSex.male)));

    await tester.enterText(find.byKey(const Key('diet-age')), '٢٨');
    await tester.enterText(find.byKey(const Key('diet-height')), '١٦٥');
    await tester.enterText(find.byKey(const Key('diet-weight')), '٧٢٫٥');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pumpAndSettle();

    final calc = t.adapter.recorded.lastWhere((r) => r.path == ApiEndpoints.calorieTarget).bodyAsMap!;
    expect((calc['age'], calc['heightCm'], calc['weightKg']), (28, 165.0, 72.5));
  });
}

void _calculatorTests() {
  // The desk does not ask for it, so every woman was worked out as a man: about 170 calories a day too many.
  testWidgets('a client not known as a man or a woman is never taken for a man: the coach picks first', (tester) async {
    await _pump(tester, const DietBuilderScreen(clientId: 'client-1', prefill: DietPrefill(age: 28, weightKg: 72)));
    await tester.enterText(find.byKey(const Key('diet-height')), '165');

    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();
    expect(t.adapter.recorded.where((r) => r.path == ApiEndpoints.calorieTarget), isEmpty);

    await tester.tap(find.text('أنثى'));
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pumpAndSettle();
    final calc = t.adapter.recorded.lastWhere((r) => r.path == ApiEndpoints.calorieTarget).bodyAsMap!;
    expect(calc['sex'], DietSex.female.api);
  });

  // C-19: an age of 5 or a height of 17 only said "Something went wrong. Try again."
  testWidgets('an age or height nobody has is said at its box, and nothing is sent', (tester) async {
    await _pump(
        tester, const DietBuilderScreen(clientId: 'client-1', prefill: DietPrefill(sex: DietSex.male, age: 5, weightKg: 90)));
    await tester.enterText(find.byKey(const Key('diet-height')), '17');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();
    expect(find.text('السن من 16 لـ 80'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('diet-age')), '25');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();
    expect(find.text('السن من 16 لـ 80'), findsNothing);
    expect(find.text('الطول من 130 لـ 220 سم'), findsOneWidget);
    expect(t.adapter.recorded.where((r) => r.path == ApiEndpoints.calorieTarget), isEmpty);

    await tester.enterText(find.byKey(const Key('diet-height')), '178');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('diet-target')), findsOneWidget);
  });

  testWidgets('without height the coach is asked to fill it in and nothing is sent', (tester) async {
    await _pump(tester, const DietBuilderScreen(clientId: 'client-1', prefill: DietPrefill()));

    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();

    expect(find.text('اختار ذكر أو أنثى، واكمل السن والطول والوزن'), findsOneWidget);
    expect(t.adapter.recorded.where((r) => r.path == ApiEndpoints.calorieTarget), isEmpty);
  });
}

void main() {
  setUp(() {
    t = buildTestApiClient();
    t.adapter.onPost(ApiEndpoints.calorieTarget, respond: (_) => t.adapter.ok({
          'bmr': 1450, 'maintenance': 2000, 'calories': 1600, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45, 'goal': 'FatLoss',
        }));
    t.adapter.onGet(ApiEndpoints.readyDiets, respond: (_) => t.adapter.ok([
          _diet('fat_loss_high_protein', 'تخسيس بأكل مصري – بروتين عالي', 'FatLoss'),
          _diet('ramadan', 'رمضان – فطار وسحور', null),
        ]));
    t.adapter.onGet(ApiEndpoints.readyDietByKey('fat_loss_high_protein'), respond: (_) => t.adapter.ok({
          'summary': _diet('fat_loss_high_protein', 'تخسيس', 'FatLoss'),
          'calories': 1600,
          'days': [
            {'dayOfWeek': 'saturday', 'plannedMeals': [_meal('الفطار: فول وبيض', 380)], 'alternatives': []},
          ],
        }));
    t.adapter.onPost(ApiEndpoints.clientDiet('client-1'), respond: (_) => t.adapter.ok({'id': 'plan-1'}));
  });

  _givingADietTests();
  _calculatorTests();
}
