import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_editor_screen.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_editor_strings.dart';

import '../../integration/helpers/test_api_client.dart';
import 'diet_editor_page.dart';
import 'diet_fixtures.dart';

/// Changing a diet the client already follows: only what the coach changed changes, and what they
/// were told is what happened.
const _s = DietEditorStrings(true);
final _menu = find.byType(PopupMenuButton<VoidCallback>);
final _save = find.byKey(const Key('diet-save'));

/// The editor on a plan with ful for breakfast on [days].
Future<TestApiClient> _open(WidgetTester tester, {List<String> days = week, int status = 200}) async {
  final t = editorServer(plan: planJson({for (final d in days) d: [mealJson('Breakfast', 'فطار')]}), saves: status);
  await openDietTab(tester, t);
  await tapWhat(tester, find.byKey(const Key('client-diet-edit')));
  return t;
}

Future<void> _onDay(WidgetTester tester, int day, String action) async {
  await tapWhat(tester, find.byKey(Key('week-day-$day')));
  await tapWhat(tester, _menu);
  await tapWhat(tester, find.text(action));
}

Iterable<Object?> _daysSent(TestApiClient t) => [for (final d in sentDiet(t)['days'] as List) (d as Map)['dayOfWeek']];

void main() {
  group('a meal', _mealTests);
  group('the foods of a meal', _foodTests);
  group('leaving and saving', _savingTests);
}

void _mealTests() {
  testWidgets('taken off one day stays on the others', (tester) async {
    final t = await _open(tester);
    await _onDay(tester, 5, 'شيلها من الجمعة بس');
    expect(find.text('فول مدمس 150 جم'), findsNothing);

    await tapWhat(tester, _save);
    expect(_daysSent(t), week.where((d) => d != 'friday'));
  });

  testWidgets('taken off one day by mistake is put back on it', (tester) async {
    await _open(tester);
    await _onDay(tester, 5, 'شيلها من الجمعة بس');
    await tapWhat(tester, find.text('تراجع'));

    expect(find.text('فول مدمس 150 جم'), findsOneWidget);
    expect(find.text('نفس الوجبات كل يوم'), findsOneWidget);
  });

  testWidgets('moved to other days opens on one of them, so it does not seem lost', (tester) async {
    final t = await _open(tester, days: ['saturday']);
    await tapWhat(tester, find.byKey(const Key('week-day-6')));
    await tapWhat(tester, find.text('فول مدمس 150 جم'));
    await tapWhat(tester, find.text('الأيام'));
    await tapWhat(tester, find.widgetWithText(FilterChip, 'السبت'));
    expect(tester.widget<FilledButton>(find.byKey(const Key('diet-meal-done'))).onPressed, isNull, reason: 'a meal needs a day');
    await tapWhat(tester, find.widgetWithText(FilterChip, 'الاتنين'));
    await tapWhat(tester, find.byKey(const Key('diet-meal-done')));

    expect(find.text('وجبات الاتنين'), findsOneWidget);
    expect(find.text('فول مدمس 150 جم'), findsOneWidget);
    await tapWhat(tester, _save);
    expect(_daysSent(t), ['monday']);
  });

  testWidgets('moved to another time of day is sent as that meal', (tester) async {
    final t = await _open(tester);
    await tapWhat(tester, find.text('فول مدمس 150 جم'));
    await tapWhat(tester, find.text('نوع الوجبة'));
    await tapWhat(tester, find.widgetWithText(ChoiceChip, 'عشا'));
    await tapWhat(tester, find.byKey(const Key('diet-meal-done')));
    await tapWhat(tester, _save);

    expect(mealsOn(sentDiet(t), 'sunday').single['mealType'], 'dinner');
  });
}

void _foodTests() {
  Future<Map<String, dynamic>> changedPlate(WidgetTester tester, Future<void> Function() change) async {
    final t = await _open(tester);
    await tapWhat(tester, find.text('فول مدمس 150 جم'));
    await change();
    await tapWhat(tester, find.byKey(const Key('diet-meal-done')));
    await tapWhat(tester, _save);
    return mealsOn(sentDiet(t), 'saturday').single;
  }

  Iterable<Object?> names(Map<String, dynamic> meal) => (meal['foods'] as List).map((f) => (f as Map)['name']);

  testWidgets('one is taken out and another put in', (tester) async {
    final meal = await changedPlate(tester, () async {
      await tapWhat(tester, find.widgetWithText(ActionChip, 'عيش بلدي'));
      await tapWhat(tester, find.byTooltip('شيل فول مدمس'));
    });
    expect(names(meal), ['عيش بلدي (Baladi bread)']);
  });

  testWidgets('one the coach types and sends with the keyboard goes on the plate', (tester) async {
    final meal = await changedPlate(tester, () async {
      await tester.enterText(find.widgetWithText(TextField, searchHint), 'طعمية من عند عم حسن');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    });
    expect(names(meal), ['فول مدمس (Ful medames)', 'طعمية من عند عم حسن']);
  });

  testWidgets('an amount left empty goes back to what it was', (tester) async {
    final meal = await changedPlate(tester, () async {
      await tester.enterText(find.widgetWithText(TextField, '150'), '');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tapWhat(tester, find.widgetWithText(ActionChip, 'عيش بلدي'));
    });
    expect((meal['foods'] as List).map((f) => (f as Map)['quantity']), [150, 1]);
  });
}

void _savingTests() {
  testWidgets('leaving without saving goes back to the client and sends nothing', (tester) async {
    final t = await _open(tester);
    await _onDay(tester, 5, 'شيلها من الجمعة بس');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapWhat(tester, find.text('اخرج'));

    expect(find.byType(DietEditorScreen), findsNothing);
    expect(find.byType(ClientDietTab), findsOneWidget);
    expect(t.adapter.recorded.where((r) => r.method == 'PUT'), isEmpty);
  });

  for (final (status, says) in [(403, _s.notYourClient), (500, _s.failed)]) {
    testWidgets('a save the server refused with $status says why and keeps what was written', (tester) async {
      await _open(tester, status: status);
      await _onDay(tester, 5, 'شيلها من الجمعة بس');
      await tapWhat(tester, _save);

      expect(find.text(says), findsOneWidget);
      expect(find.byType(DietEditorScreen), findsOneWidget);
      expect(tester.widget<FilledButton>(_save).onPressed, isNotNull, reason: 'it can be tried again');
    });
  }
}
