import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_draft.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_editor_screen.dart';

import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';

const _tall = Phone(size: Size(390, 1600), textScale: 1);
const _week = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

/// The client's server: no plan, or [plan], and it takes a written one.
TestApiClient _server({Map<String, dynamic>? plan}) {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.dietFoods, respond: (_) => t.adapter.ok(foodsJson()))
    ..onGet(ApiEndpoints.clientDiet('c1'), respond: (_) => t.adapter.ok({'plan': plan, 'lastWeek': []}))
    ..onPut(ApiEndpoints.clientDiet('c1'), respond: (_) => t.adapter.ok({'id': 'plan-2'}));
  return t;
}

Future<void> _openTab(WidgetTester tester, TestApiClient t, {Phone phone = _tall}) => pumpOnPhone(
      tester,
      const Scaffold(body: ClientDietTab(clientId: 'c1', isArabic: true)),
      phone: phone,
      overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    );

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _sent(TestApiClient t) => t.adapter.recorded.lastWhere((r) => r.method == 'PUT').bodyAsMap!;

List<Map<String, dynamic>> _mealsOf(Map<String, dynamic> body, String day) =>
    ((body['days'] as List).cast<Map>().firstWhere((d) => d['dayOfWeek'] == day)['meals'] as List).cast<Map<String, dynamic>>();

Future<void> _startWriting(WidgetTester tester, TestApiClient t, {Phone phone = _tall}) async {
  await _openTab(tester, t, phone: phone);
  await _tap(tester, find.byKey(const Key('client-diet-give')));
  await _tap(tester, find.byKey(const Key('diet-start-written')));
}

Future<void> _writesAMeal(WidgetTester tester) async {
  final t = _server();
  await _startWriting(tester, t);

  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'رز مطبوخ'));
  await _tap(tester, find.byTooltip('أكتر'));
  expect(find.widgetWithText(TextField, '200'), findsOneWidget, reason: '150 and a serving more');
  expect(tester.widget<Text>(find.byKey(const Key('diet-meal-kcal'))).data, '260 سعرة');
  await tester.enterText(find.widgetWithText(TextField, 'دوّر على أكلة أو اكتبها بكلامك'), 'سلطة بلدي كبيرة');
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(find.text('رز مطبوخ 200 جم · سلطة بلدي كبيرة'), findsOneWidget, reason: 'the line still typed is part of the meal');

  await _tap(tester, find.byKey(const Key('diet-save')));

  final body = _sent(t);
  expect((body['isEdit'], body['name'], body['target']), (false, 'خطة أكل مخصوصة', null));
  for (final day in _week) {
    expect(_mealsOf(body, day).single['foods'], hasLength(2), reason: day);
  }
  expect(find.text('الخطة وصلت للعميل ✅'), findsOneWidget);
}

Future<void> _changesOneDay(WidgetTester tester) async {
  final t = _server(plan: planJson({
    'saturday': [mealJson('Breakfast', 'فطار')],
    'sunday': [mealJson('Breakfast', 'فطار')],
    'monday': [mealJson('Breakfast', 'فطار الاتنين', kcal: 300)],
  }));
  await _openTab(tester, t);
  await _tap(tester, find.byKey(const Key('client-diet-edit')));
  expect(tester.widget<FilledButton>(find.byKey(const Key('diet-save'))).onPressed, isNull, reason: 'nothing changed yet');

  await _tap(tester, find.widgetWithText(ChoiceChip, 'السبت'));
  await _tap(tester, find.byType(PopupMenuButton<VoidCallback>));
  await _tap(tester, find.text('عدّلها في السبت بس'));
  await tester.enterText(find.widgetWithText(TextField, '150'), '٣٠٠');
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  await _tap(tester, find.byKey(const Key('diet-save')));

  final body = _sent(t);
  double amount(String day) => ((_mealsOf(body, day).single['foods'] as List).single as Map)['quantity'] as double;
  expect((amount('saturday'), amount('sunday'), amount('monday')), (300, 150, 150));
  expect((body['isEdit'], body['nameEn'], (body['target'] as Map)['calories']), (true, 'Fat loss', 1600));
}

Future<void> _asksBeforeLosing(WidgetTester tester) async {
  await _startWriting(tester, _server());
  await _tap(tester, find.byKey(const Key('diet-add-breakfast')));
  await _tap(tester, find.widgetWithText(ActionChip, 'عيش بلدي'));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));

  await _tap(tester, find.byTooltip('شيل الوجبة'));
  await _tap(tester, find.text('تراجع'));
  expect(find.text('عيش بلدي × 1'), findsOneWidget, reason: 'a removed meal can be brought back');

  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('تخرج من غير حفظ؟'), findsOneWidget);
  await _tap(tester, find.text('كمّل كتابة'));
  expect(find.byType(DietEditorScreen), findsOneWidget);
}

Future<void> _addsSwapNoteAndDays(WidgetTester tester) async {
  final t = _server();
  await _startWriting(tester, t);
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'رز مطبوخ'));
  await _tap(tester, find.text('بديل للوجبة (اختياري)'));
  await _tap(tester, find.widgetWithText(ActionChip, 'فراخ مشوية').last);
  await _tap(tester, find.text('ملاحظة (اختياري)'));
  await tester.enterText(find.byKey(const Key('diet-meal-note')), 'بعد التمرين بساعة');
  await _tap(tester, find.text('الأيام'));
  await _tap(tester, find.widgetWithText(FilterChip, 'الجمعة'));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  await _tap(tester, find.byKey(const Key('diet-save')));

  final body = _sent(t);
  expect([for (final d in body['days'] as List) (d as Map)['dayOfWeek']], _week.where((d) => d != 'friday'));
  final lunch = _mealsOf(body, 'saturday').single;
  expect(lunch['note'], 'بعد التمرين بساعة');
  expect((lunch['swap'] as Map)['name'], 'بديل الغدا: فراخ مشوية');
}

Future<void> _fits(WidgetTester tester, Phone phone) async {
  await _startWriting(tester, _server(), phone: phone);
  expect(tester.takeException(), isNull);
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'فراخ مشوية'));
  await tester.enterText(find.widgetWithText(TextField, 'دوّر على أكلة أو اكتبها بكلامك'), 'رز');
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await _tap(tester, find.widgetWithText(ListTile, 'رز مطبوخ'));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(tester.takeException(), isNull);
  expect(find.byKey(const Key('diet-day-kcal')), findsOneWidget);
}

void main() {
  testWidgets('the coach writes a meal: it reaches the client for every day', _writesAMeal);
  testWidgets('the coach changes a meal on one day, with Arabic digits, and the rest stays', _changesOneDay);
  testWidgets('a removed meal can be undone, and leaving with a written plan asks first', _asksBeforeLosing);
  testWidgets('swap, note and days are optional and are sent when written', _addsSwapNoteAndDays);
  for (final phone in const [Phone(), Phone.android, Phone.iphone]) {
    testWidgets('writing a meal fits ${phone.size.width.toInt()} wide, text x${phone.textScale}', (t) => _fits(t, phone));
  }
  test('a blank plan is not an edit', () => expect(DietDraft.blank(name: 'خطة').isEdit, isFalse));
}
