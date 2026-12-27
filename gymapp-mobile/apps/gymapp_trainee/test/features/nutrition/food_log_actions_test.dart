import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/nutrition_log_screen.dart';

import '../../integration/helpers/let_network_answer.dart';
import '../../integration/helpers/mock_http_adapter.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';

Map<String, dynamic> _food(String name, int calories) =>
    {'name': name, 'quantity': 100, 'unit': 'g', 'calories': calories, 'protein': 10, 'carbs': 5, 'fat': 2};

/// The food log in Arabic over a server whose breakfast holds foul, then eggs, and which knows rice.
class _FoodLog {
  final api = buildTestApiClient();

  _FoodLog({List<Map<String, dynamic>>? breakfast, List<Map<String, dynamic>>? known}) {
    final server = api.adapter;
    server
      ..onGet(ApiEndpoints.foodLog,
          respond: (_) => server.ok({
                'id': 'log-1',
                'userId': 'm1',
                'date': '2026-12-26',
                'meals': [
                  {'id': 'meal-1', 'mealType': 'Breakfast', 'foodItems': breakfast ?? [_food('Foul', 110), _food('Eggs', 150)]},
                ],
              }))
      ..onGet(ApiEndpoints.foodDatabase,
          respond: (_) => server.ok(known ??
              [
                {...Samples.foodItem(id: 'rice'), 'name': 'Rice', 'nameArabic': 'رز', 'caloriesPerServing': 130.0},
              ]))
      ..onPost(ApiEndpoints.foodLog, respond: (_) => server.created('log-1'));
    for (final i in [0, 1]) {
      server.onDelete('${ApiEndpoints.foodLog}/meals/meal-1/items/$i', respond: (_) => server.noContent());
    }
  }

  List<RecordedRequest> sent(String method) => api.adapter.recorded.where((r) => r.method == method).toList();

  Future<void> open(WidgetTester tester) async {
    await PhoneScene(const NutritionLogScreen(), textScale: 1, overrides: [
      authProvider.overrideWith(SignedInMember.new),
      apiClientProvider.overrideWithValue(api.apiClient),
    ]).show(tester, Phone.iphone);
    await letNetworkAnswer(tester);
  }

  /// Opens the "add food" sheet and types [food] in its search.
  Future<void> search(WidgetTester tester, String food) async {
    await tester.tap(find.text('إضافة وجبة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, food);
    await letNetworkAnswer(tester);
    await tester.pumpAndSettle();
  }

  /// Picks rice in the "add food" sheet, types [grams] and taps «إضافة».
  Future<void> addRice(WidgetTester tester, String grams) async {
    await search(tester, 'رز');
    await tester.tap(find.text('رز').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, grams);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await letNetworkAnswer(tester);
  }
}

void main() {
  group('adding food', _addTests);
  group('removing food', _removeTests);
  group('in Arabic', _arabicTests);
}

void _addTests() {
  testWidgets('saves the grams typed with the calories and macros of that amount', (tester) async {
    final log = _FoodLog();
    await log.open(tester);

    await log.addRice(tester, '200');

    final body = log.sent('POST').single.bodyAsMap!;
    expect((body['userId'], body['gymId'], body['mealType']), ('m1', 'g1', 'breakfast'));
    expect(body['foodItems'], [
      {'name': 'رز (Rice)', 'quantity': 200.0, 'unit': 'g', 'calories': 260.0, 'protein': 14.0, 'carbs': 40.0, 'fat': 8.0},
    ]);
    expect(find.text('إضافة طعام'), findsNothing, reason: 'the sheet closes once it is saved');
    expect(log.sent('GET').where((r) => r.path == ApiEndpoints.foodLog), hasLength(2), reason: 'the day shows it');
  });

  testWidgets('grams typed on an Arabic keyboard count too', (tester) async {
    final log = _FoodLog();
    await log.open(tester);

    await log.addRice(tester, '٢٥٠');

    expect((log.sent('POST').single.bodyAsMap!['foodItems'] as List).single['quantity'], 250.0);
  });

  for (final grams in ['', '0']) {
    testWidgets('with ${grams.isEmpty ? 'no' : grams} grams nothing is saved and the member is told why', (tester) async {
      final log = _FoodLog();
      await log.open(tester);

      await log.addRice(tester, grams);

      expect(log.sent('POST'), isEmpty);
      expect(find.text('الرجاء إدخال كمية أكبر من صفر'), findsOneWidget);
    });
  }
}

void _removeTests() {
  testWidgets('takes out that food and loads the day again', (tester) async {
    final log = _FoodLog();
    await log.open(tester);

    await tester.tap(find.byIcon(Icons.delete_outline).at(1));
    await letNetworkAnswer(tester);

    expect(log.sent('DELETE').single.path, '${ApiEndpoints.foodLog}/meals/meal-1/items/1');
    expect(log.sent('GET'), hasLength(2));
  });

  // The server knows a food by its place in the meal: once foul is gone, eggs take its place,
  // and a second request for the same place removes them too.
  testWidgets('two quick taps remove one food, not the next one as well', (tester) async {
    final log = _FoodLog();
    await log.open(tester);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.delete_outline).first, warnIfMissed: false);
    await letNetworkAnswer(tester);

    expect(log.sent('DELETE'), hasLength(1));
  });
}

void _arabicTests() {
  testWidgets('a meal ticked from the diet reads in Arabic, with its amount in words the member uses', (tester) async {
    final log = _FoodLog(breakfast: [
      {..._food('بلح (Date)', 88), 'quantity': 4, 'unit': 'pc'},
      {..._food('لبن (Milk)', 210), 'quantity': 350, 'unit': 'ml'},
    ]);
    await log.open(tester);

    expect(find.text('بلح'), findsOneWidget);
    expect(find.text('× 4 • 88 سعرة'), findsOneWidget);
    expect(find.text('350 مل • 210 سعرة'), findsOneWidget);
    expect(find.textContaining(RegExp('[A-Za-z]')), findsNothing);
  });

  testWidgets('a food nobody has says so, instead of an empty box', (tester) async {
    final log = _FoodLog(known: const []);
    await log.open(tester);

    await log.search(tester, 'سوشي');

    expect(find.text('مفيش أكل بالاسم ده. جرّب كلمة تانية.'), findsOneWidget);
  });

  testWidgets('the calories of a food found are said in Arabic', (tester) async {
    final log = _FoodLog();
    await log.open(tester);

    await log.search(tester, 'رز');

    expect(find.text('130 سعرة في 100 جم'), findsOneWidget);
  });

  testWidgets('opened again, the sheet starts empty and not on the last search', (tester) async {
    final log = _FoodLog();
    await log.open(tester);
    await log.addRice(tester, '100');

    await tester.tap(find.text('إضافة وجبة'));
    await tester.pumpAndSettle();

    expect(find.text('130 سعرة في 100 جم'), findsNothing);
  });
}
