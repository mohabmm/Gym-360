import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';

import '../features/nutrition/diet_fixtures.dart';
import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// Giving a client a ready diet from their page, in the whole coach app: what the app knows of the
/// client is filled in, and nothing the coach did not mean is ever given.
late TestApiClient t;

final _today = DateTime.now();
final _give = find.byKey(const Key('diet-give'));
final _weight = find.byKey(const Key('diet-weight'));

String _text(WidgetTester tester, String key) => tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

/// [path] is answered only once the returned function is called.
void Function() _hold(String path) {
  final answer = Completer<void>();
  t.apiClient.dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) async {
    if (request.path == path && request.method == 'POST') await answer.future;
    handler.next(request);
  }));
  return answer.complete;
}

/// The client's page, on Diet: no plan yet.
Future<CoachApp> _openDiet(WidgetTester tester) async {
  final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.nutrition}, phone: const Size(600, 2400));
  await app.go('/clients/client-1');
  await tester.ensureVisible(find.widgetWithText(Tab, 'Diet'));
  await tapAndSettle(tester, find.widgetWithText(Tab, 'Diet'));
  return app;
}

/// The calculator behind "a ready diet".
Future<CoachApp> _openCalculator(WidgetTester tester) async {
  final app = await _openDiet(tester);
  await tapAndSettle(tester, find.byKey(const Key('client-diet-give')));
  await tapAndSettle(tester, find.byKey(const Key('diet-start-ready')));
  return app;
}

Future<CoachApp> _pickADiet(WidgetTester tester) async {
  final app = await _openCalculator(tester);
  await tester.enterText(find.byKey(const Key('diet-height')), '165');
  await tapAndSettle(tester, find.byKey(const Key('diet-calculate')));
  await tapAndSettle(tester, find.byKey(const Key('diet-fat_loss')));
  return app;
}

Map<String, dynamic> _weighIn(String date, double? weight, {String unit = 'kg'}) => {
      'id': date, 'userId': 'client-1', 'gymId': kGymId, 'source': 'TrainerMeasured', 'loggedBy': 'trainer-1', 'date': date, 'weight': weight, 'weightUnit': unit, 'createdAt': '${date}T10:00:00Z',
    };

void _knows({required DateTime born, required List<Map<String, dynamic>> weights}) => t.adapter
  ..onGet(ApiEndpoints.gymMemberById(kGym, kClientMember),
      respond: (_) => t.adapter.ok({...Samples.clientUser(), 'gender': 'Female', 'dateOfBirth': born.toIso8601String().split('T').first}))
  ..onGet(ApiEndpoints.clientProgressJourney(const ClientId('client-1')),
      respond: (_) => t.adapter.ok({'userId': 'client-1', 'entries': weights, 'goal': {'goal': 'LoseFat'}}));

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
    final day = {'dayOfWeek': 'saturday', 'plannedMeals': [mealJson('Lunch', 'Chicken and rice', kcal: 850)], 'alternatives': <Object>[]};
    t.adapter
      ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
      ..onGet(ApiEndpoints.dietTemplates, respond: (_) => t.adapter.ok(<Object>[]))
      ..onGet(ApiEndpoints.clientDiet('client-1'), respond: (_) => t.adapter.ok({'plan': null, 'lastWeek': <Object>[]}))
      ..onPost(ApiEndpoints.clientDiet('client-1'), respond: (_) => t.adapter.ok({'id': 'plan-1'}))
      ..onPut(ApiEndpoints.clientDiet('client-1'), respond: (_) => t.adapter.ok({'id': 'plan-1'}))
      ..onPost(ApiEndpoints.calorieTarget,
          respond: (_) => t.adapter.ok(
              {'bmr': 1450, 'maintenance': 2000, 'calories': 1600, 'proteinGrams': 140, 'carbsGrams': 155, 'fatGrams': 45}))
      ..onGet(ApiEndpoints.readyDiets,
          respond: (_) => t.adapter.ok([
                {'key': 'fat_loss', 'name': 'Fat loss', 'nameAr': 'تخسيس', 'goal': 'FatLoss', 'mealsPerDay': 3},
              ]))
      ..onGet(ApiEndpoints.readyDietByKey('fat_loss'),
          respond: (_) => t.adapter.ok({'summary': {'key': 'fat_loss', 'name': 'Fat loss', 'nameAr': 'تخسيس'}, 'calories': 1600, 'days': [day]}));
  });
  group('what the app knows of the client', _prefillTests);
  group('giving', _givingTests);
}

void _prefillTests() {
  for (final (birthday, days, age) in [('today', 0, 30), ('tomorrow', 1, 29), ('yesterday', -1, 30)]) {
    testWidgets('is filled in: their birthday is $birthday, so they are $age', (tester) async {
      _knows(
        born: DateTime(_today.year - 30, _today.month, _today.day + days),
        weights: [_weighIn('2026-10-01', 80), _weighIn('2026-11-01', 154, unit: 'lb'), _weighIn('2026-12-01', null)],
      );
      await _openCalculator(tester);

      expect((_text(tester, 'diet-age'), _text(tester, 'diet-weight')), ('$age', '70'), reason: 'the last weight, in kilos');
      for (final chosen in ['Female', 'Fat loss']) {
        expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, chosen)).selected, isTrue, reason: chosen);
      }
    });
  }

  testWidgets('is left for the coach to type when it is not known or could not be loaded', (tester) async {
    t.adapter.onGet(ApiEndpoints.clientProgressJourney(const ClientId('client-1')), respond: (_) => t.adapter.error(500));
    await _openCalculator(tester);

    expect((_text(tester, 'diet-age'), _text(tester, 'diet-weight')), ('', ''));
    await tapAndSettle(tester, find.byKey(const Key('diet-calculate')));
    expect(t.sent('POST', ApiEndpoints.calorieTarget), isEmpty);
  });
}

void _givingTests() {
  setUp(() => _knows(born: DateTime(_today.year - 28), weights: [_weighIn('2026-12-01', 72)]));

  testWidgets('a ready diet reaches the client and the coach is back on their page', (tester) async {
    final app = await _pickADiet(tester);
    await tapAndSettle(tester, _give);

    expect(app.sent('POST', ApiEndpoints.clientDiet('client-1')), hasLength(1));
    expect(find.byType(DietBuilderScreen), findsNothing);
    expect(find.byType(ClientDietTab), findsOneWidget);
  });

  testWidgets('a ready diet changed first is given as changed, and the coach is back on their page', (tester) async {
    final app = await _pickADiet(tester);
    await tapAndSettle(tester, find.byKey(const Key('diet-edit-first')));
    await tapAndSettle(tester, find.byKey(const Key('diet-save')));

    expect(app.sent('POST', ApiEndpoints.clientDiet('client-1')), isEmpty);
    expect(app.sent('PUT', ApiEndpoints.clientDiet('client-1')), hasLength(1));
    expect(find.byType(ClientDietTab), findsOneWidget);
  });

  testWidgets('while it is on its way Back waits, so the coach hears whether it arrived', (tester) async {
    final arrive = _hold(ApiEndpoints.clientDiet('client-1'));
    await _pickADiet(tester);
    await tester.tap(_give);
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DietBuilderScreen), findsOneWidget);
    arrive();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DietBuilderScreen), findsNothing);
    expect(find.byType(ClientDietTab), findsOneWidget, reason: 'only the calculator closes');
  });

  testWidgets('a weight changed while the calories are worked out is not given the old ones', (tester) async {
    final answer = _hold(ApiEndpoints.calorieTarget);
    await _openCalculator(tester);
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();

    await tester.enterText(_weight, '92');
    answer();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('diet-target')), findsNothing, reason: 'those were for 72 kg');
  });

  testWidgets('leaving while the calories are worked out breaks nothing', (tester) async {
    final answer = _hold(ApiEndpoints.calorieTarget);
    await _openCalculator(tester);
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tester.tap(find.byKey(const Key('diet-calculate')));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DietBuilderScreen), findsNothing);

    answer();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
