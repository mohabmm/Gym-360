import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_share_screen.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_template_models.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_templates_screen.dart';

import '../../phone/phone_harness.dart';
import 'diet_templates_server.dart';

/// Giving a template: to several clients at once from the page, or to one from their own page.
final _send = find.byKey(const Key('diet-share-send'));
final _sharePath = ApiEndpoints.dietTemplateShare('cut');

Finder _row(String id) => find.byKey(ValueKey('diet-share-$id'));
Finder _size(String id) => find.byKey(ValueKey('diet-share-size-$id'));

Future<DietServer> _open(WidgetTester tester, {bool sizes = true}) async {
  final server = DietServer(templates: [templateJson('cut', 'تنشيف الصيف', sizes: sizes)]);
  await openPage(tester, server, const DietTemplatesScreen());
  await tapOn(tester, find.byKey(const Key('diet-template-cut-share')));
  return server;
}

List<Object?> _given(DietServer server) => server.sent('POST', _sharePath)['clients'] as List;

void main() {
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
    expect(find.text('ماشي على: رمضان'), findsOneWidget);

    await tapOn(tester, _row('omar'));
    await tapOn(tester, _send);
    expect(find.textContaining('عمر علي'), findsWidgets);
    expect(find.text('الخطة الجديدة هتاخد مكان خطة الأكل اللي ماشي عليها عمر علي.'), findsOneWidget);
    await tapOn(tester, find.text('رجوع'));
    expect(server.count('POST', _sharePath), 0);

    await tapOn(tester, _send);
    await tapOn(tester, find.byKey(const Key('diet-share-replace')));
    expect(_given(server), [
      {'clientId': 'omar', 'calories': null},
    ]);
  });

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
    await tapOn(tester, find.byKey(const Key('diet-size-calculate')));
    await tester.enterText(find.byKey(const Key('diet-age')), '30');
    await tester.enterText(find.byKey(const Key('diet-height')), '165');
    await tester.enterText(find.byKey(const Key('diet-weight')), '70');
    await tapOn(tester, find.byKey(const Key('diet-calculate')));
    expect(find.text('اختار نظام أكل جاهز'), findsNothing, reason: 'the diet is chosen already');
    await tapOn(tester, find.byKey(const Key('diet-use-target')));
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
  });

  testWidgets('a template in the coach\'s own words only is given as written', (tester) async {
    await _open(tester, sizes: false);
    await tapOn(tester, _row('mona'));
    expect(_size('mona'), findsNothing);
  });

  testWidgets('a send that fails keeps the choices to send again', (tester) async {
    final server = await _open(tester);
    server.refusesShare = true;
    await tapOn(tester, _row('mona'));
    await tapOn(tester, _send);

    expect(find.text('حد من اللي اخترتهم مابقاش عنده باقة شغالة معاك.'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(_row('mona')).value, isTrue);
  });

  testWidgets('from a client\'s own page: my templates, then only that client', (tester) async {
    final server = DietServer();
    server.t.adapter.onGet(ApiEndpoints.clientDiet('mona'), respond: (_) => server.t.adapter.ok({'plan': null, 'lastWeek': const []}));
    await openPage(tester, server, const Scaffold(body: ClientDietTab(clientId: 'mona', isArabic: true)));
    await tapOn(tester, find.byKey(const Key('client-diet-give')));
    await tapOn(tester, find.byKey(const Key('diet-start-template')));
    await tapOn(tester, find.text('تنشيف الصيف · 2000 سعرة'));

    expect(_row('sara'), findsNothing);
    await tapOn(tester, _send);
    expect(_given(server), [
      {'clientId': 'mona', 'calories': null},
    ]);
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

    expect(find.text('ماشي دلوقتي على «رمضان». الجديدة هتاخد مكانها.'), findsOneWidget);
    expect(find.byKey(const Key('diet-start-template')), findsNothing, reason: 'the coach has no templates');
  });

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
