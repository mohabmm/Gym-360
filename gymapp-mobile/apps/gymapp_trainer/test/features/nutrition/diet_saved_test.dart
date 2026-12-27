import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_editor_strings.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';

/// After the coach saves a diet: the client's page shows the new one, and a diet that did not
/// reach the server is still there to send again.
const _allDays = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];
const _target = {'bmr': 1450, 'maintenance': 2000, 'calories': 1600, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45};

late TestApiClient t;
late String _meal;
bool _previewLoads = true;

Map<String, dynamic> _plan() => planJson({
      for (final day in _allDays) day: [mealJson('Lunch', _meal, kcal: 850)]
    });

Future<void> _open(WidgetTester tester, Widget page) => pumpOnPhone(
      tester,
      Scaffold(body: page),
      phone: const Phone(size: Size(600, 2400), textScale: 1),
      overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    );

int _writes(String method) =>
    t.adapter.recorded.where((r) => r.method == method && r.path == ApiEndpoints.clientDiet(kClientId)).length;

void main() {
  setUp(() {
    t = buildTestApiClient();
    _previewLoads = true;
    _meal = 'الغدا: فراخ ورز';
    t.adapter
      ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
      ..onGet(ApiEndpoints.clientDiet(kClientId), respond: (_) => t.adapter.ok({'plan': _plan(), 'lastWeek': <Object>[]}))
      ..onGet(ApiEndpoints.readyDietByKey('fat_loss'), respond: (_) => _previewLoads
          ? t.adapter.ok({'summary': <String, Object>{'key': 'fat_loss', 'name': 'Fat loss'}, 'calories': 1600, 'days': _plan()['days']})
          : t.adapter.error(500))
      ..onPost(ApiEndpoints.calorieTarget, respond: (_) => t.adapter.ok(_target))
      ..onGet(ApiEndpoints.readyDiets, respond: (_) => t.adapter.ok([
            {'key': 'fat_loss', 'name': 'Fat loss', 'nameAr': 'تخسيس', 'goal': 'FatLoss', 'mealsPerDay': 3},
          ]));
  });
  _editTests();
  _calculatorTests();
}

/// Opens the client's plan and doubles the beans, so there is something to save.
Future<void> _changeAnAmount(WidgetTester tester) async {
  await _open(tester, const ClientDietTab(clientId: kClientId, isArabic: true));
  await tapAndSettle(tester, find.byKey(const Key('client-diet-edit')));
  await tapAndSettle(tester, find.text('فول مدمس 150 جم'));
  await tester.enterText(find.widgetWithText(TextField, '150'), '300');
  await tapAndSettle(tester, find.byKey(const Key('diet-meal-done')));
}

void _editTests() {
  testWidgets("today's meals on the client's page are the ones just saved, not the old ones", (tester) async {
    t.adapter.onPut(ApiEndpoints.clientDiet(kClientId), respond: (_) {
      _meal = 'الغدا: سمك وسلطة';
      return t.adapter.ok({'id': 'plan-2'});
    });
    await _changeAnAmount(tester);

    await tapAndSettle(tester, find.byKey(const Key('diet-save')));

    expect(_writes('PUT'), 1);
    expect(find.textContaining('سمك وسلطة'), findsWidgets);
    expect(find.textContaining('فراخ ورز'), findsNothing);
  });

  testWidgets('a diet that could not be saved stays open to save again', (tester) async {
    t.adapter.onPut(ApiEndpoints.clientDiet(kClientId), respond: (_) => t.adapter.error(500));
    await _changeAnAmount(tester);

    await tapAndSettle(tester, find.byKey(const Key('diet-save')));
    expect(find.byKey(const Key('diet-save')), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const Key('diet-save')));
    expect(_writes('PUT'), 2);
  });
}

void _calculatorTests() {
  const prefill = DietPrefill(sex: DietSex.female, age: 28, weightKg: 72, goal: DietGoal.fatLoss);

  Future<void> pickADiet(WidgetTester tester) async {
    await _open(tester, const DietBuilderScreen(clientId: kClientId, prefill: prefill));
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tapAndSettle(tester, find.byKey(const Key('diet-calculate')));
    await tapAndSettle(tester, find.byKey(const Key('diet-fat_loss')));
  }

  testWidgets('a target worked out for another weight cannot be given: changing the weight clears it', (tester) async {
    await pickADiet(tester);
    expect(find.byKey(const Key('diet-give')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('diet-weight')), '92');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('diet-give')), findsNothing);
    expect(find.textContaining('1600'), findsNothing);
  });

  testWidgets('a diet for a client of another coach is refused with the reason, and not called given', (tester) async {
    t.adapter.onPost(ApiEndpoints.clientDiet(kClientId), respond: (_) => t.adapter.error(403));
    await pickADiet(tester);

    await tapAndSettle(tester, find.byKey(const Key('diet-give')));

    expect(_writes('POST'), 1);
    expect(find.byKey(const Key('diet-give')), findsOneWidget, reason: 'still on the page');
    expect(find.text(const DietEditorStrings(true).notYourClient), findsOneWidget);
  });

  testWidgets("a diet's sample day that cannot load says so with a retry, instead of loading for ever", (tester) async {
    _previewLoads = false;
    await _open(tester, const DietBuilderScreen(clientId: kClientId, prefill: prefill));
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tapAndSettle(tester, find.byKey(const Key('diet-calculate')));
    await tester.tap(find.byKey(const Key('diet-fat_loss')));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(seconds: 1));
    }

    expect(find.byType(LinearProgressIndicator), findsNothing);
    _previewLoads = true;
    await tapAndSettle(tester, find.text(const DietEditorStrings(true).retry));
    expect(find.textContaining('فول مدمس'), findsWidgets);
  });
}
