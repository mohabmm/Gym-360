import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_templates_screen.dart';

import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';
import 'diet_templates_server.dart';

/// The coach's "Diet plans" page: their own templates, written once, changed, deleted, or started
/// from a ready diet.
final _create = find.byKey(const Key('diet-template-new'));
final _card = find.byKey(const Key('diet-template-cut'));
final _save = find.byKey(const Key('diet-save'));

Future<void> _addRiceForLunch(WidgetTester tester) async {
  await tapOn(tester, find.byKey(const Key('diet-add-lunch')));
  await tapOn(tester, find.widgetWithText(ActionChip, 'رز مطبوخ'));
  await tapOn(tester, find.byKey(const Key('diet-meal-done')));
}

Future<void> _menu(WidgetTester tester, String action) async {
  await tapOn(tester, find.descendant(of: _card, matching: find.byType(PopupMenuButton<VoidCallback>)));
  await tapOn(tester, find.text(action));
}

void main() {
  group('writing one', _writing);
  group('from another diet', _fromAnotherDiet);
  group('the page', _page);
}

void _writing() {
  testWidgets('a coach with no template is told what one is for, and writes the first', (tester) async {
    final server = DietServer(templates: []);
    await openPage(tester, server, const DietTemplatesScreen());
    expect(find.text('لسه معندكش قوالب'), findsOneWidget);

    await tapOn(tester, _create);
    await _addRiceForLunch(tester);
    await tapOn(tester, _save);
    expect(server.count('POST', ApiEndpoints.dietTemplates), 0, reason: 'the client will read its name, so it is asked for first');
    await tester.enterText(find.byKey(const Key('diet-name')), 'تنشيف خفيف');
    await tapOn(tester, find.byKey(const Key('diet-details-done')));

    final body = server.sent('POST', ApiEndpoints.dietTemplates);
    expect((body['name'], (body['days'] as List).length), ('تنشيف خفيف', 7));
    expect(find.text('القالب اتحفظ ✅'), findsOneWidget);
    expect(find.text('لسه معندكش قوالب'), findsNothing);
    expect(find.byKey(const Key('diet-template-new-share')), findsOneWidget, reason: 'the list shows the new one');
  });

  testWidgets('closing the name keeps the template open and saves nothing', (tester) async {
    final server = DietServer(templates: []);
    await openPage(tester, server, const DietTemplatesScreen());
    await tapOn(tester, _create);
    await _addRiceForLunch(tester);
    await tapOn(tester, _save);
    await tapOn(tester, find.byTooltip('اقفل'));

    expect(_save, findsOneWidget);
    expect(server.count('POST', ApiEndpoints.dietTemplates), 0);
  });

  testWidgets('a template opens with its meals; the change is saved to it, not as a new one', (tester) async {
    final server = DietServer();
    await openPage(tester, server, const DietTemplatesScreen());
    expect(find.descendant(of: _card, matching: find.text('2000 سعرة · 3 وجبات')), findsOneWidget);

    await tapOn(tester, find.text('تنشيف الصيف'));
    expect(find.text('عدّل القالب'), findsOneWidget);
    await tapOn(tester, find.text('فول مدمس 150 جم'));
    await tester.enterText(find.widgetWithText(TextField, '150'), '300');
    await tapOn(tester, find.byKey(const Key('diet-meal-done')));
    await tapOn(tester, _save);

    final body = server.sent('PUT', ApiEndpoints.dietTemplateById('cut'));
    final meal = ((body['days'] as List).first as Map)['meals'] as List;
    expect((((meal.single as Map)['foods'] as List).single as Map)['quantity'], 300);
    expect(server.count('POST', ApiEndpoints.dietTemplates), 0);
  });

  testWidgets('deleting asks first and says the clients keep their plans', (tester) async {
    final server = DietServer();
    await openPage(tester, server, const DietTemplatesScreen());

    await _menu(tester, 'امسح');
    expect(find.text('العملاء اللي أخدوه خطتهم هتفضل زي ما هي.'), findsOneWidget);
    await tapOn(tester, find.text('لأ'));
    expect(server.count('DELETE', ApiEndpoints.dietTemplateById('cut')), 0);

    await _menu(tester, 'امسح');
    await tapOn(tester, find.byKey(const Key('diet-template-delete')));
    expect(server.count('DELETE', ApiEndpoints.dietTemplateById('cut')), 1);
    expect(_card, findsNothing);
  });
}

void _fromAnotherDiet() {
  testWidgets('a ready diet opens to be changed and is saved as the coach\'s own', (tester) async {
    final server = DietServer();
    await openPage(tester, server, const DietTemplatesScreen());

    await tapOn(tester, find.byKey(const Key('diet-ready-ramadan')));
    expect(find.text('رمضان – فطار وسحور'), findsOneWidget);
    await tapOn(tester, _save);

    final body = server.sent('POST', ApiEndpoints.dietTemplates);
    expect((body['name'], body['nameEn'], body['isEdit']), ('رمضان – فطار وسحور', 'Ramadan', false));
  });

  // Found in review: the plan's own name ("Mona after the baby") went to every client who got the template.
  testWidgets("a client's plan is kept as a template under a new name, without what was written to that client", (tester) async {
    final server = DietServer();
    final lunch = {...mealJson('Lunch', 'الغدا: فول'), 'note': 'عشان السكر'};
    server.t.adapter.onGet(ApiEndpoints.clientDiet('mona'),
        respond: (_) => server.t.adapter.ok({'plan': planJson({for (final d in week) d: [lunch]}), 'lastWeek': const []}));
    await openPage(tester, server, const Scaffold(body: ClientDietTab(clientId: 'mona', isArabic: true)));

    await tapOn(tester, find.byKey(const Key('client-diet-more')));
    await tapOn(tester, find.text('احفظها في قوالبي'));
    expect(find.text('تخسيس بأكل مصري'), findsNothing);
    await tapOn(tester, _save);
    expect(find.text('العميل هيشوف الاسم ده'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('diet-name')), 'تنشيف خفيف');
    await tapOn(tester, find.byKey(const Key('diet-details-done')));

    final body = server.sent('POST', ApiEndpoints.dietTemplates);
    expect((body['name'], body['nameEn']), ('تنشيف خفيف', null));
    expect(jsonEncode(body), isNot(contains('السكر')));
    expect((((body['days'] as List).first as Map)['meals'] as List).single['name'], 'الغدا: فول');
    expect(server.count('PUT', ApiEndpoints.clientDiet('mona')), 0, reason: "the client's own plan is not touched");
    expect(find.text('القالب اتحفظ ✅'), findsOneWidget);
  });
}

void _page() {
  testWidgets('in English a template goes by its English name', (tester) async {
    final server = DietServer(templates: [{...cutJson, 'nameEn': 'Summer cut'}]);
    await openPage(tester, server, const DietTemplatesScreen(), phone: const Phone(size: Size(390, 1600), textScale: 1, locale: 'en'));
    expect(find.text('Summer cut'), findsOneWidget);
    expect(find.text('2000 kcal · 3 meals'), findsOneWidget);
  });

  testWidgets('the page that could not load says so and tries again', (tester) async {
    final server = DietServer()..isDown = true;
    await openPage(tester, server, const DietTemplatesScreen());
    expect(find.text('لسه معندكش قوالب'), findsNothing, reason: 'not known is not none');

    server.isDown = false;
    await tapOn(tester, find.text('جرّب تاني'));
    expect(_card, findsOneWidget);
  });

  for (final phone in const [Phone(), Phone.android, Phone.iphone, Phone(locale: 'en')]) {
    testWidgets('fits ${phone.size.width.round()} wide, text x${phone.textScale}, ${phone.locale}', (tester) async {
      final server = DietServer(templates: [{...cutJson, 'name': 'خطة تنشيف طويلة الاسم جداً لعملاء الصيف والأجازة الجاية'}]);
      await openPage(tester, server, const DietTemplatesScreen(), phone: phone);
      expect(tester.takeException(), isNull);
    });
  }
}
