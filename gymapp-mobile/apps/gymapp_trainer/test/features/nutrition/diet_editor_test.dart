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
const _search = 'دوّر على أكلة أو اكتبها بكلامك';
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
  if (what.evaluate().isEmpty) await tester.scrollUntilVisible(what, 120, scrollable: find.byType(Scrollable).last);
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
  expect(tester.widget<Text>(find.byKey(const Key('diet-meal-energy'))).data, '260 سعرة · بروتين 5 جم');
  await tester.enterText(find.widgetWithText(TextField, _search), 'سلطة بلدي كبيرة');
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

  await _tap(tester, find.byKey(const Key('week-day-6')));
  await _tap(tester, find.text('فول مدمس 150 جم'));
  await _tap(tester, find.text('عدّلها في السبت بس'));
  expect(find.text('الأيام'), findsNothing, reason: 'the change is for that day');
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

  await _tap(tester, find.byType(PopupMenuButton<VoidCallback>));
  await _tap(tester, find.text('شيلها من كل أيامها'));
  await _tap(tester, find.text('تراجع'));
  expect(find.text('عيش بلدي × 1'), findsOneWidget, reason: 'a removed meal can be brought back');
  await _tap(tester, find.byType(PopupMenuButton<VoidCallback>));
  await _tap(tester, find.text('شيلها من كل أيامها'));
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
  expect(find.text('تراجع'), findsNothing, reason: 'a late undo would lose newer work');

  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('تخرج من غير حفظ؟'), findsOneWidget);
  await _tap(tester, find.text('كمّل كتابة'));
  expect(find.byType(DietEditorScreen), findsOneWidget);
}

Future<void> _keepsAnOpenMeal(WidgetTester tester) async {
  await _startWriting(tester, _server());
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'رز مطبوخ'));
  for (final leave in [() => tester.binding.handlePopRoute(), () => tester.tap(find.byTooltip('اقفل'))]) {
    await leave();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('كمّل كتابة'));
    expect(find.byKey(const Key('diet-meal-done')), findsOneWidget);
  }
  await _tap(tester, find.byTooltip('اقفل'));
  await _tap(tester, find.text('اخرج'));
  expect(find.byType(DietEditorScreen), findsOneWidget);
  expect(find.byKey(const Key('diet-add-lunch')), findsOneWidget, reason: 'its place is still empty');
}

Future<void> _asksWhichFood(WidgetTester tester) async {
  await _startWriting(tester, _server());
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await tester.enterText(find.widgetWithText(TextField, _search), 'ed');
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(find.text('اختار من اللي تحت، أو ضيفها زي ما هي'), findsOneWidget, reason: 'cooked and grilled both fit');
}

Future<void> _changesOneOfEveryDay(WidgetTester tester) async {
  final t = _server(plan: planJson({for (final d in _week) d: [mealJson('Breakfast', 'فطار')]}));
  await _openTab(tester, t);
  await _tap(tester, find.byKey(const Key('client-diet-edit')));
  expect(find.text('نفس الوجبات كل يوم'), findsOneWidget);
  await _tap(tester, find.byKey(const Key('week-day-5')));
  await _tap(tester, find.byType(PopupMenuButton<VoidCallback>));
  await _tap(tester, find.text('عدّلها في الجمعة بس'));
  await _tap(tester, find.byTooltip('أقل'));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(find.text('وجبات الجمعة'), findsOneWidget);
  await _tap(tester, find.byKey(const Key('diet-save')));

  final body = _sent(t);
  double amount(String day) => ((_mealsOf(body, day).single['foods'] as List).single as Map)['quantity'] as double;
  expect([for (final d in _week) amount(d)], [150, 150, 150, 150, 150, 150, 100]);
}

Future<void> _addsSwapNoteAndDays(WidgetTester tester) async {
  final t = _server();
  await _startWriting(tester, t);
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'رز مطبوخ'));
  await _tap(tester, find.text('بديل للوجبة'));
  await _tap(tester, find.widgetWithText(ActionChip, 'فراخ مشوية').last);
  await _tap(tester, find.text('ملاحظة'));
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

/// Fills [type]'s empty place with one [food].
Future<void> _writes(WidgetTester tester, String type, String food) async {
  await _tap(tester, find.byKey(Key('diet-add-$type')));
  await _tap(tester, find.widgetWithText(ActionChip, food));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
}

Future<void> _setsTarget(WidgetTester tester, String kcal) async {
  await tester.enterText(find.byKey(const Key('diet-target-field')), kcal);
  await _tap(tester, find.byKey(const Key('diet-details-done')));
}

Future<void> _asksOnceADayIsPicked(WidgetTester tester) async {
  final t = _server(plan: planJson({for (final d in _week) d: [mealJson('Breakfast', 'فطار')]}));
  await _openTab(tester, t);
  await _tap(tester, find.byKey(const Key('client-diet-edit')));
  await _tap(tester, find.text('فول مدمس 150 جم'));
  expect(find.text('الفطار · كل يوم'), findsOneWidget, reason: 'nothing to ask before a day is picked');
  await _tap(tester, find.byTooltip('اقفل'));

  await _tap(tester, find.byKey(const Key('week-day-1')));
  await _tap(tester, find.text('فول مدمس 150 جم'));
  await _tap(tester, find.text('عدّلها في الاتنين بس'));
  await tester.enterText(find.widgetWithText(TextField, '150'), '300');
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  await _tap(tester, find.byKey(const Key('diet-save')));
  final body = _sent(t);
  double amount(String day) => ((_mealsOf(body, day).single['foods'] as List).single as Map)['quantity'] as double;
  expect([for (final d in _week) amount(d)], [150, 150, 300, 150, 150, 150, 150]);
}

Future<void> _doesNotCountTypedFood(WidgetTester tester) async {
  await _startWriting(tester, _server());
  await _tap(tester, find.byKey(const Key('diet-set-target')));
  await _setsTarget(tester, '1800');
  await _writes(tester, 'breakfast', 'عيش بلدي');
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await tester.enterText(find.widgetWithText(TextField, _search), 'طبق كشري');
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(find.textContaining('اللي كتبته بكلامك مش محسوب'), findsOneWidget);
  expect(find.textContaining('فاضل له'), findsNothing, reason: 'the koshary takes some of it');
}

Future<void> _keepsTypedDetails(WidgetTester tester) async {
  await _startWriting(tester, _server());
  await _tap(tester, find.byKey(const Key('diet-details')));
  await tester.enterText(find.byKey(const Key('diet-name')), 'خطة الصيف');
  await tester.tapAt(const Offset(200, 40));
  await tester.pumpAndSettle();
  await _setsTarget(tester, '1800');
  expect(find.text('خطة الصيف'), findsOneWidget);
  expect(find.text('فاضل 1800'), findsOneWidget);
}

Future<void> _countsDownToTheTarget(WidgetTester tester) async {
  final t = _server();
  await _startWriting(tester, t);
  await _tap(tester, find.byKey(const Key('diet-set-target')));
  await _setsTarget(tester, '400');
  expect(find.text('من 1000 لـ 5000 سعرة'), findsOneWidget);
  await _setsTarget(tester, '1000');
  expect(find.text('فاضل 1000'), findsOneWidget);

  await _writes(tester, 'breakfast', 'عيش بلدي');
  await _writes(tester, 'lunch', 'فراخ مشوية');
  expect(find.text('فاضل له 542 سعرة'), findsOneWidget, reason: 'dinner is the only one left');

  await _tap(tester, find.byKey(const Key('diet-add-dinner')));
  expect(find.text('فاضل 542 لليوم'), findsOneWidget);
  await tester.enterText(find.widgetWithText(TextField, _search), 'رز');
  await tester.pumpAndSettle();
  await _tap(tester, find.widgetWithText(ListTile, 'رز مطبوخ'));
  await tester.enterText(find.widgetWithText(TextField, '150'), '500');
  await tester.pumpAndSettle();
  expect(find.text('زيادة 108 عن هدف اليوم'), findsOneWidget);
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(find.text('زيادة 108'), findsOneWidget);

  await _tap(tester, find.byKey(const Key('diet-save')));
  expect((_sent(t)['target'] as Map)['calories'], 1000);
}

Future<void> _keepsTheReadyPlansShape(WidgetTester tester) async {
  final t = _server(plan: planJson({for (final d in _week) d: [mealJson('Breakfast', 'الفطار'), mealJson('Dinner', 'السحور')]}));
  await _openTab(tester, t);
  await _tap(tester, find.byKey(const Key('client-diet-edit')));
  expect(find.text('اكتبه'), findsNothing, reason: 'no lunch may be on purpose');
  expect(find.byKey(const Key('diet-add-lunch')), findsOneWidget, reason: 'and it can still be added');
}

Future<void> _fits(WidgetTester tester, Phone phone) async {
  await _startWriting(tester, _server(), phone: phone);
  expect(tester.takeException(), isNull);
  await _tap(tester, find.byKey(const Key('diet-add-lunch')));
  await _tap(tester, find.widgetWithText(ActionChip, 'فراخ مشوية'));
  await tester.enterText(find.widgetWithText(TextField, _search), 'رز');
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  await _tap(tester, find.widgetWithText(ListTile, 'رز مطبوخ'));
  await _tap(tester, find.byKey(const Key('diet-meal-done')));
  expect(tester.takeException(), isNull);
  expect(find.byKey(const Key('diet-day-energy')), findsOneWidget);
}

void main() {
  testWidgets('the coach writes a meal: it reaches the client for every day', _writesAMeal);
  testWidgets('the coach changes a meal on one day, with Arabic digits, and the rest stays', _changesOneDay);
  testWidgets('a removed meal can be undone, and leaving with a written plan asks first', _asksBeforeLosing);
  testWidgets('closing an open meal by Back or ✕ asks first', _keepsAnOpenMeal);
  testWidgets('a typed word that fits several foods asks which one', _asksWhichFood);
  testWidgets('one day of an every-day meal is changed on its own', _changesOneOfEveryDay);
  testWidgets('the day counts down to the target while meals are written', _countsDownToTheTarget);
  testWidgets('once a day is picked, an every-day meal asks: this day or all', _asksOnceADayIsPicked);
  testWidgets('typed food is said not to be counted, and nothing is promised for the last meal', _doesNotCountTypedFood);
  testWidgets('a tap beside the name and target keeps them', _keepsTypedDetails);
  testWidgets('a plan that leaves a meal out is not asked for it', _keepsTheReadyPlansShape);
  testWidgets('swap, note and days are optional and are sent when written', _addsSwapNoteAndDays);
  for (final phone in const [Phone(), Phone.android, Phone.iphone]) {
    testWidgets('writing a meal fits ${phone.size.width.toInt()} wide, text x${phone.textScale}', (t) => _fits(t, phone));
  }
  test('a blank plan is not an edit', () => expect(DietDraft.blank(name: 'خطة').isEdit, isFalse));
}
