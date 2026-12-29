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

  /// What is in the breakfast.
  List<Map<String, dynamic>> breakfast = [_food('Foul', 110), _food('Eggs', 150)];

  /// What a search finds; null when it fails.
  List<Map<String, dynamic>>? found = [
    {...Samples.foodItem(id: 'rice'), 'name': 'Rice', 'nameArabic': 'رز', 'caloriesPerServing': 130.0},
  ];

  /// The next foods are not saved.
  bool refuses = false;

  _FoodLog() {
    final server = api.adapter;
    server
      ..onGet(ApiEndpoints.foodLog,
          respond: (_) => server.ok({
                'id': 'log-1',
                'userId': 'm1',
                'date': '2026-12-26',
                'totalCalories': 390,
                'totalProtein': 21,
                'meals': [
                  {'id': 'meal-1', 'mealType': 'Breakfast', 'foodItems': breakfast},
                ],
              }))
      ..onGet(ApiEndpoints.foodDatabase, respond: (_) => found == null ? server.error(500) : server.ok(found))
      ..onPost(ApiEndpoints.foodLog, respond: (_) => refuses ? server.error(500) : server.created('log-1'));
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

  /// Picks rice in the "add food" sheet, types [grams] and taps «إضافة».
  Future<void> addRice(WidgetTester tester, String grams) async {
    await tester.tap(find.text('إضافة وجبة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'رز');
    await letNetworkAnswer(tester);
    await tester.tap(find.text('رز').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, grams);
    await tester.pumpAndSettle();
    await pressAdd(tester);
  }

  Future<void> pressAdd(WidgetTester tester) async {
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await letNetworkAnswer(tester);
  }
}

void main() {
  group('adding food', _addTests);
  group('searching a food', _searchTests);
  group('the day', _dayTests);
  group('removing food', _removeTests);
}

/// What the "add food" sheet itself says. A bar at the foot of the page sat on its button.
Finder _inSheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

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

  testWidgets('a food with another name in brackets is saved under its first one', (tester) async {
    final log = _FoodLog();
    log.found = [{...log.found!.single, 'name': "Ta'ameya (Falafel)", 'nameArabic': 'رز (فلافل)'}];
    await log.open(tester);
    await tester.tap(find.text('إضافة وجبة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'رز');
    await letNetworkAnswer(tester);
    await tester.tap(find.text('رز (فلافل)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await letNetworkAnswer(tester);

    final saved = (log.sent('POST').single.bodyAsMap!['foodItems'] as List).single['name'] as String;
    final shown = DietFoodModel(name: saved, quantity: 100, unit: 'g');
    expect((shown.displayName(true), shown.displayName(false)), ('رز', "Ta'ameya (Falafel)"));
  });
  _amountTests();

  testWidgets('when it could not be saved, the button under the message works at once', (tester) async {
    final log = _FoodLog()..refuses = true;
    await log.open(tester);
    await log.addRice(tester, '200');
    expect(_inSheet('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);

    log.refuses = false;
    await log.pressAdd(tester);

    expect(log.sent('POST'), hasLength(2));
    expect(find.text('إضافة طعام'), findsNothing);
  });
}

void _amountTests() {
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
      expect(_inSheet('الكمية لازم تكون أكبر من صفر'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '100');
      await log.pressAdd(tester);
      expect(log.sent('POST'), hasLength(1), reason: 'what it says does not sit on the button');
    });
  }

  for (final (answer, saved) in [('أيوه، ضيفها', 1), ('لأ، أعدّلها', 0)]) {
    testWidgets('five kilos of rice is asked about, and «$answer» ${saved == 1 ? 'saves it' : 'does not'}', (tester) async {
      final log = _FoodLog();
      await log.open(tester);

      await log.addRice(tester, '5000');
      expect(log.sent('POST'), isEmpty);
      expect(find.text('5 كيلو من رز؟'), findsOneWidget);
      await tester.tap(find.text(answer));
      await letNetworkAnswer(tester);

      expect(log.sent('POST'), hasLength(saved));
      expect(find.text('5000'), saved == 1 ? findsNothing : findsOneWidget);
    });
  }
}

void _searchTests() {
  Future<void> search(WidgetTester tester, String words) async {
    await tester.tap(find.text('إضافة وجبة'));
    await tester.pumpAndSettle();
    if (words.isNotEmpty) await tester.enterText(find.byType(TextField).first, words);
    await letNetworkAnswer(tester);
  }

  testWidgets('the next time the box is empty, and so is the list under it', (tester) async {
    final log = _FoodLog();
    await log.open(tester);
    await search(tester, 'رز');
    expect(find.text('130 سعرة / 100 جم'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await search(tester, '');

    expect(find.text('130 سعرة / 100 جم'), findsNothing);
  });

  for (final (what, found, says) in [
    ('a food the list does not have', <Map<String, dynamic>>[], 'مفيش أكل بالاسم ده'),
    ('a search the server could not answer', null, 'البحث ماتمّش، جرّب تاني'),
  ]) {
    testWidgets('$what says so', (tester) async {
      final log = _FoodLog()..found = found;
      await log.open(tester);

      await search(tester, 'كشري');

      expect(find.text(says), findsOneWidget);
    });
  }
}

void _dayTests() {
  testWidgets('each food reads in the app\'s language with its amount and calories', (tester) async {
    final log = _FoodLog()
      ..breakfast = [
        {..._food('فول مدمس (Ful medames)', 165), 'quantity': 150},
        {..._food('عيش بلدي (loaf)', 225), 'quantity': 1.5, 'unit': 'pc'},
      ];
    await log.open(tester);

    for (final text in ['390 سعرة حرارية', '21 جم', 'فول مدمس', '150 جم • 165 سعرة', 'عيش بلدي', '1½ رغيف • 225 سعرة']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });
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
