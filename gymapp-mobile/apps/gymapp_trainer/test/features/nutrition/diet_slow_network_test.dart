import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_builder_screen.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_editor_screen.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_share_screen.dart';
import 'package:gymapp_trainer/features/nutrition/templates/diet_templates_screen.dart';

import 'diet_templates_server.dart';

/// Found in review: on a weak signal a tap looked dead, opened a page twice, or its answer was
/// lost, and clients showed without names. A gym's basement is where these pages are used.
const _late = Duration(seconds: 5);
final _send = find.byKey(const Key('diet-share-send'));
final _sharePath = ApiEndpoints.dietTemplateShare('cut');

Finder _row(String id) => find.byKey(ValueKey('diet-share-$id'));

/// The share page over the templates page, with [server] as slow as it says from the start.
Future<void> _openShare(WidgetTester tester, DietServer server) async {
  await openPage(tester, server, const DietTemplatesScreen());
  await tester.tap(find.byKey(const Key('diet-template-cut-share')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _answer(WidgetTester tester) async {
  await tester.pump(_late);
  await tester.pumpAndSettle();
}

void main() {
  group('giving a template', _giving);
  group('opening', _opening);
}

void _giving() {
  testWidgets('nobody can be ticked before their names are there', (tester) async {
    final server = DietServer()..slow[DietServer.roster] = _late;
    await _openShare(tester, server);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await _answer(tester);
    expect(find.text('منى حسن'), findsOneWidget);
  });

  testWidgets('names that did not load are asked for again', (tester) async {
    final server = DietServer()..isRosterDown = true;
    await _openShare(tester, server);
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNothing);

    server.isRosterDown = false;
    await tapOn(tester, find.text('جرّب تاني'));
    expect(find.text('منى حسن'), findsOneWidget);
  });

  testWidgets('while it is being sent, Back waits and the choice cannot change', (tester) async {
    final server = DietServer()..slow[_sharePath] = _late;
    await _openShare(tester, server);
    await tapOn(tester, _row('mona'));
    await tapAndLook(tester, _send);

    await tester.tap(_row('sara'), warnIfMissed: false);
    await tester.tap(_send, warnIfMissed: false);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(DietShareScreen), findsOneWidget);

    await _answer(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('الخطة وصلت لعميل واحد ✅'), findsOneWidget);
    expect(find.byType(DietShareScreen), findsNothing);
    expect(server.count('POST', _sharePath), 1);
  });

  testWidgets('the calculator opens once however often it is asked for', (tester) async {
    final server = DietServer()..slow[DietServer.clientDetail] = _late;
    await _openShare(tester, server);
    await tapOn(tester, _row('mona'));
    await tapOn(tester, find.byKey(const ValueKey('diet-share-size-mona')));
    final calculate = find.byKey(const Key('diet-size-calculate'));
    await tapAndLook(tester, calculate);
    expect(find.descendant(of: calculate, matching: find.byType(CircularProgressIndicator)), findsOneWidget);
    await tester.tap(calculate, warnIfMissed: false);

    await _answer(tester);
    expect(find.byType(DietBuilderScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DietBuilderScreen), findsNothing);
  });

  testWidgets('the calculator does not open over the list once the coach moved on', (tester) async {
    final server = DietServer()..slow[DietServer.clientDetail] = _late;
    await _openShare(tester, server);
    await tapOn(tester, _row('mona'));
    await tapOn(tester, find.byKey(const ValueKey('diet-share-size-mona')));
    await tapAndLook(tester, find.byKey(const Key('diet-size-calculate')));
    await tapAndLook(tester, find.byKey(const Key('diet-size-done')));

    await _answer(tester);
    expect(find.byType(DietBuilderScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

void _opening() {
  testWidgets('a template on its way says so, and opens alone', (tester) async {
    final server = DietServer()..slow[ApiEndpoints.dietTemplateById('cut')] = _late;
    await openPage(tester, server, const DietTemplatesScreen());
    await tapAndLook(tester, find.text('تنشيف الصيف'));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tapAndLook(tester, find.byKey(const Key('diet-template-new')));

    await _answer(tester);
    expect(find.byType(DietEditorScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('عدّل القالب'), findsOneWidget);
  });

  testWidgets('two taps in the same instant save it once and leave the page under it open', (tester) async {
    final server = DietServer()..slow[ApiEndpoints.dietTemplates] = _late;
    await openPage(tester, server, const DietTemplatesScreen());
    await _answer(tester);
    await tapOn(tester, find.byKey(const Key('diet-ready-ramadan')));
    await tester.tap(find.byKey(const Key('diet-save')));
    await tester.tap(find.byKey(const Key('diet-save')));
    await tester.pump();

    await _answer(tester);
    await _answer(tester);
    expect(server.count('POST', ApiEndpoints.dietTemplates), 1);
    expect(find.byType(DietEditorScreen), findsNothing);
    expect(find.byType(DietTemplatesScreen), findsOneWidget);
  });

  testWidgets('a new template being saved cannot be left, so it is not saved twice', (tester) async {
    final server = DietServer()..slow[ApiEndpoints.dietTemplates] = _late;
    await openPage(tester, server, const DietTemplatesScreen());
    await _answer(tester);
    await tapOn(tester, find.byKey(const Key('diet-ready-ramadan')));
    await tapAndLook(tester, find.byKey(const Key('diet-save')));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.byType(DietEditorScreen), findsOneWidget);

    await _answer(tester);
    await _answer(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(DietEditorScreen), findsNothing);
    expect(server.count('POST', ApiEndpoints.dietTemplates), 1);
  });

  testWidgets('templates that did not load are not taken for none', (tester) async {
    final server = DietServer()..isDown = true;
    server.t.adapter.onGet(ApiEndpoints.clientDiet('mona'), respond: (_) => server.t.adapter.ok({'plan': null, 'lastWeek': const []}));
    await openPage(tester, server, const Scaffold(body: ClientDietTab(clientId: 'mona', isArabic: true)));
    await tapOn(tester, find.byKey(const Key('client-diet-give')));
    expect(find.text('قوالبك ماحمّلتش. دوس عشان تجرّب تاني.'), findsOneWidget);

    server.isDown = false;
    await tapOn(tester, find.text('قوالبك ماحمّلتش. دوس عشان تجرّب تاني.'));
    await tapOn(tester, find.byKey(const Key('diet-start-template')));
    expect(find.text('تنشيف الصيف · 2000 سعرة'), findsOneWidget);
  });
}
