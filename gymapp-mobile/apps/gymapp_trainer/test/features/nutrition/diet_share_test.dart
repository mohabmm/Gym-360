import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_share_row.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_share_screen.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_template_models.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_templates_screen.dart';

import '../../phone/phone_harness.dart';
import 'diet_fixtures.dart';
import 'diet_templates_server.dart';

/// Giving a template: to several clients at once from the page, or to one from their own page.
final _send = find.byKey(const Key('diet-share-send'));
final _sharePath = ApiEndpoints.dietTemplateShare('cut');

Finder _row(String id) => find.byKey(ValueKey('diet-share-$id'));
Finder _size(String id) => find.byKey(ValueKey('diet-share-size-$id'));

Future<DietServer> _open(WidgetTester tester, {Map<String, dynamic> template = cutJson}) async {
  final server = DietServer(templates: [template]);
  await openPage(tester, server, const DietTemplatesScreen());
  await tapOn(tester, find.byKey(const Key('diet-template-cut-share')));
  return server;
}

Future<DietServer> _openWith(WidgetTester tester, {required List<Map<String, dynamic>> clients}) async {
  final server = DietServer()..clients = clients;
  await openPage(tester, server, const DietTemplatesScreen());
  await tapOn(tester, find.byKey(const Key('diet-template-cut-share')));
  return server;
}

/// The calculator's answer for a client is 1650 kcal.
Future<void> _workOutFromBody(WidgetTester tester) async {
  await tapOn(tester, find.byKey(const Key('diet-size-calculate')));
  await tapOn(tester, find.text('أنثى'));
  await tester.enterText(find.byKey(const Key('diet-age')), '30');
  await tester.enterText(find.byKey(const Key('diet-height')), '165');
  await tester.enterText(find.byKey(const Key('diet-weight')), '70');
  await tapOn(tester, find.byKey(const Key('diet-calculate')));
  expect(find.text('اختار نظام أكل جاهز'), findsNothing, reason: 'the diet is chosen already');
  await tapOn(tester, find.byKey(const Key('diet-use-target')));
}

List<Object?> _given(DietServer server) => server.sent('POST', _sharePath)['clients'] as List;

void main() {
  group('choosing who', _choosing);
  group('sizing', _sizing);
  group('when it is refused', _refused);
  group("from a client's page", _fromAClient);
  group('on every phone', _onPhones);
}

void _choosing() {
  testWidgets('two clients get it at once, as written, in one send', (tester) async {
    final server = await _open(tester);
    expect(tester.widget<FilledButton>(_send).onPressed, isNull, reason: 'nobody is chosen yet');

    await tapOn(tester, _row('mona'));
    await tapOn(tester, _row('sara'));
    await tapOn(tester, _send);

    expect(_given(server), [
      {'clientId': 'mona', 'calories': null},
      {'clientId': 'sara', 'calories': null},
    ]);
    expect(server.count('POST', _sharePath), 1);
    expect(find.text('الخطة وصلت لعميلين ✅'), findsOneWidget);
    expect(find.byType(DietTemplatesScreen), findsOneWidget);
  });

  testWidgets('a client who follows a plan is named before it is replaced', (tester) async {
    final server = await _open(tester);
    expect(find.text('الخطة الحالية: رمضان · 1900 سعرة'), findsOneWidget);

    await tapOn(tester, _row('omar'));
    await tapOn(tester, _send);
    expect(find.textContaining('عمر علي'), findsWidgets);
    expect(find.textContaining('الخطة الجديدة هتاخد مكان خطة عمر علي الحالية.'), findsOneWidget);
    await tapOn(tester, find.text('رجوع'));
    expect(server.count('POST', _sharePath), 0);

    await tapOn(tester, _send);
    await tapOn(tester, find.byKey(const Key('diet-share-replace')));
    expect(_given(server), [
      {'clientId': 'omar', 'calories': null},
    ]);
  });

  testWidgets('everyone at once: each who follows a plan is named, those with none come first', (tester) async {
    final server = await _openWith(tester, clients: const [
      {'clientId': 'omar', 'planName': 'رمضان', 'calories': 1900},
      {'clientId': 'sara', 'planName': 'تنشيف', 'calories': 0},
      {'clientId': 'mona', 'planName': null, 'calories': 0},
    ]);
    double top(String id) => tester.getTopLeft(_row(id)).dy;
    expect(top('mona'), lessThan(top('sara')), reason: 'she is the one waiting for a diet');
    expect(top('sara'), lessThan(top('omar')));
    expect(find.text('الخطة الحالية: تنشيف'), findsOneWidget, reason: 'no calories are known, so none are said');

    await tapOn(tester, find.byKey(const Key('diet-share-all')));
    await tapOn(tester, _send);
    expect(find.textContaining('سارة سمير، عمر علي'), findsOneWidget);
    await tapOn(tester, find.byKey(const Key('diet-share-replace')));

    expect({for (final c in _given(server)) (c as Map)['clientId']}, {'mona', 'sara', 'omar'});
  });

  testWidgets('a second tap on "everyone" takes them all off', (tester) async {
    await _open(tester);
    await tapOn(tester, find.byKey(const Key('diet-share-all')));
    await tapOn(tester, find.byKey(const Key('diet-share-all')));
    expect(tester.widget<FilledButton>(_send).onPressed, isNull);
  });

  testWidgets('with many clients one is found by name', (tester) async {
    await _openWith(tester, clients: [
      for (final id in ['mona', 'sara', 'omar', 'a', 'b', 'c', 'd', 'e']) {'clientId': id, 'planName': null, 'calories': 0},
    ]);
    await tester.enterText(find.byKey(const Key('diet-share-search')), 'منى');
    await tester.pumpAndSettle();
    expect(find.byType(DietShareRow), findsOneWidget);
    expect(_row('mona'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('diet-share-search')), 'زيزي');
    await tester.pumpAndSettle();
    expect(find.text('مفيش عميل بالاسم ده'), findsOneWidget);
  });
}

void _sizing() {
  testWidgets('one client gets other calories, seen as real amounts first; the rest stay as written', (tester) async {
    final server = await _open(tester);
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _row('sara'));

    await tapOn(tester, _size('mona'));
    await tapOn(tester, find.byTooltip('أقل'));
    await tapOn(tester, find.byTooltip('أقل'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.textContaining('فول مدمس 150 جم'), findsOneWidget);
    expect(server.t.adapter.recorded.lastWhere((r) => r.path == ApiEndpoints.dietTemplatePreview('cut')).q('calories'), '1900');
    await tapOn(tester, find.byKey(const Key('diet-size-done')));

    expect(find.descendant(of: _size('mona'), matching: find.text('1900 سعرة')), findsOneWidget);
    await tapOn(tester, _send);
    expect(_given(server), [
      {'clientId': 'mona', 'calories': 1900},
      {'clientId': 'sara', 'calories': null},
    ]);
  });

  testWidgets('the calories can be worked out from the client\'s body', (tester) async {
    final server = await _open(tester);
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _size('mona'));
    await _workOutFromBody(tester);
    await tapOn(tester, find.byKey(const Key('diet-size-done')));
    await tapOn(tester, _send);

    expect((_given(server).single as Map)['calories'], 1650);
  });

  testWidgets('sizes stop at the ends the server allows', (tester) async {
    final server = DietServer();
    const template = DietTemplateModel(id: 'cut', name: 'تنشيف', calories: 1250, mealsPerDay: 3, sizes: (min: 1200, max: 1300));
    await openPage(tester, server, const DietShareScreen(template: template, onlyClient: 'mona'));
    await tapOn(tester, _size('mona'));

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('أقل'), warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    expect(find.text('1200'), findsOneWidget);
    expect(find.text('القالب ده يتظبط من 1200 لـ 1300 سعرة بس'), findsNothing, reason: 'the button stops by itself');
  });

  testWidgets('a body that needs more than the template can be is told where it stops', (tester) async {
    final server = DietServer();
    const template = DietTemplateModel(id: 'cut', name: 'تنشيف', calories: 1250, mealsPerDay: 3, sizes: (min: 1200, max: 1300));
    await openPage(tester, server, const DietShareScreen(template: template, onlyClient: 'mona'));
    await tapOn(tester, _size('mona'));
    await _workOutFromBody(tester);

    expect(find.text('1300'), findsOneWidget);
    expect(find.text('القالب ده يتظبط من 1200 لـ 1300 سعرة بس'), findsOneWidget);
  });

  testWidgets('before sending, the day is seen with its protein and what is not counted in it', (tester) async {
    final server = await _open(tester, template: {...cutJson, 'hasTypedFoods': true});
    final lunch = {...mealJson('Lunch', 'الغدا: فول'), 'totalProtein': 32.4};
    server.dayJson = planJson({'saturday': [lunch], 'sunday': [mealJson('Lunch', 'الغدا: رز')]});
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _size('mona'));

    expect(find.text('سعرات منى حسن'), findsOneWidget);
    expect(find.text('شكل يوم في الخطة · 400 سعرة · بروتين 32 جم'), findsOneWidget);
    expect(find.text('ده يوم السبت، وباقي الأيام بنفس النسبة'), findsOneWidget);
    expect(find.text('الأكل اللي كتبته بكلامك هيفضل زي ما هو، وسعراته مش محسوبة هنا'), findsOneWidget);
  });

  testWidgets('a template in the coach\'s own words only is given as written', (tester) async {
    await _open(tester, template: {...cutJson, 'sizes': null});
    await tapOn(tester, _row('mona'));
    expect(_size('mona'), findsNothing);
  });
}

void _refused() {
  testWidgets('a send that fails keeps the choices to send again', (tester) async {
    final server = await _open(tester);
    server.refusesShare = true;
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _send);

    expect(find.text('حد من اللي اخترتهم مابقاش عنده باقة شغالة معاك.'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(_row('mona')).value, isTrue);
  });

  testWidgets('someone whose package ended leaves the list, and is not sent the next time', (tester) async {
    final server = await _open(tester);
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _row('sara'));
    server
      ..refusesShare = true
      ..gone.add('sara');
    await tapOn(tester, _send);
    expect(_row('sara'), findsNothing);

    server.refusesShare = false;
    await tapOn(tester, _send);
    expect([for (final c in _given(server)) (c as Map)['clientId']], ['mona']);
  });

  testWidgets('a refusal that is not about a client is not said to be about one', (tester) async {
    final server = await _open(tester);
    server.shareRefusal = 'FEATURE_NOT_AVAILABLE';
    server.refusesShare = true;
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _send);
    expect(find.text('حد من اللي اخترتهم مابقاش عنده باقة شغالة معاك.'), findsNothing);
  });
}

void _fromAClient() {
  testWidgets('from a client\'s own page: my templates, then only that client', (tester) async {
    final server = DietServer();
    server.t.adapter.onGet(ApiEndpoints.clientDiet('mona'),
        respond: (_) => server.t.adapter.ok({
              'plan': server.count('POST', _sharePath) == 0 ? null : planJson(const {}),
              'lastWeek': const [],
            }));
    await openPage(tester, server, const Scaffold(body: ClientDietTab(clientId: 'mona', isArabic: true)));
    await tapOn(tester, find.byKey(const Key('client-diet-give')));
    await tapOn(tester, find.byKey(const Key('diet-start-template')));
    await tapOn(tester, find.text('تنشيف الصيف · 2000 سعرة'));

    expect(_row('sara'), findsNothing);
    await tapOn(tester, _send);
    expect(_given(server), [
      {'clientId': 'mona', 'calories': null},
    ]);
    expect(find.text('تخسيس بأكل مصري'), findsOneWidget, reason: "the client's page shows the plan they have now");
  });

  testWidgets('a client who follows a plan: the coach is told before giving another', (tester) async {
    final server = DietServer(templates: []);
    server.t.adapter.onGet(ApiEndpoints.clientDiet('omar'), respond: (_) => server.t.adapter.ok({
          'plan': {'id': 'p', 'name': 'رمضان', 'dailyCalorieTarget': 1900, 'macroTargets': <String, Object>{}, 'days': const []},
          'lastWeek': const [],
        }));
    await openPage(tester, server, const Scaffold(body: ClientDietTab(clientId: 'omar', isArabic: true)));
    await tapOn(tester, find.byKey(const Key('client-diet-more')));
    await tapOn(tester, find.text('خطة أكل جديدة بدلها'));

    expect(find.text('الخطة الحالية: «رمضان». الجديدة هتاخد مكانها.'), findsOneWidget);
    expect(find.byKey(const Key('diet-start-template')), findsNothing, reason: 'the coach has no templates');
  });
}

void _onPhones() {
  for (final phone in const [Phone(), Phone.iphone, Phone(locale: 'en')]) {
    testWidgets('fits ${phone.size.width.round()} wide, text x${phone.textScale}, ${phone.locale}', (tester) async {
      final server = DietServer();
      const template = DietTemplateModel(id: 'cut', name: 'خطة تنشيف طويلة الاسم جداً', calories: 2000, mealsPerDay: 3, sizes: (min: 1200, max: 3200), hasTypedFoods: true);
      await openPage(tester, server, const DietShareScreen(template: template), phone: phone);
      await tapOn(tester, _row('omar'));
      expect(tester.takeException(), isNull);
      await tapOn(tester, _size('omar'));
      expect(tester.takeException(), isNull);
    });
  }
}
