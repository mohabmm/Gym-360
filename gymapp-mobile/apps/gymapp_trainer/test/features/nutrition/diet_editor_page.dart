import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';

import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';

/// Client c1's diet tab and the editor behind it, over a server the test looks into.
const tallPhone = Phone(size: Size(390, 1600), textScale: 1);
const searchHint = 'دوّر على أكلة أو اكتبها بكلامك';
const week = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

/// The client's server: no plan, or [plan]; it takes a written one, or answers [saves].
TestApiClient editorServer({Map<String, dynamic>? plan, int saves = 200}) {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
    ..onGet(ApiEndpoints.clientDiet('c1'), respond: (_) => t.adapter.ok({'plan': plan, 'lastWeek': []}))
    ..onPut(ApiEndpoints.clientDiet('c1'), respond: (_) => saves == 200 ? t.adapter.ok({'id': 'plan-2'}) : t.adapter.error(saves));
  return t;
}

Future<void> openDietTab(WidgetTester tester, TestApiClient t, {Phone phone = tallPhone}) => pumpOnPhone(
      tester,
      const Scaffold(body: ClientDietTab(clientId: 'c1', isArabic: true)),
      phone: phone,
      overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    );

Future<void> tapWhat(WidgetTester tester, Finder what) async {
  if (what.evaluate().isEmpty) await tester.scrollUntilVisible(what, 120, scrollable: find.byType(Scrollable).last);
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

Map<String, dynamic> sentDiet(TestApiClient t) => t.adapter.recorded.lastWhere((r) => r.method == 'PUT').bodyAsMap!;

List<Map<String, dynamic>> mealsOn(Map<String, dynamic> body, String day) =>
    ((body['days'] as List).cast<Map>().firstWhere((d) => d['dayOfWeek'] == day)['meals'] as List).cast<Map<String, dynamic>>();

Future<void> startWriting(WidgetTester tester, TestApiClient t, {Phone phone = tallPhone}) async {
  await openDietTab(tester, t, phone: phone);
  await tapWhat(tester, find.byKey(const Key('client-diet-give')));
  await tapWhat(tester, find.byKey(const Key('diet-start-written')));
}
