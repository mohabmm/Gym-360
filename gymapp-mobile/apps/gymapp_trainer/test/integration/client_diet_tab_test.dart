import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/nutrition/diet/client_diet_tab.dart';

import '../features/nutrition/diet_fixtures.dart';
import 'helpers/test_api_client.dart';

const _days = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

Map<String, dynamic> _threeMeals() => planJson({
      for (final day in _days)
        day: [
          mealJson('Breakfast', 'الفطار: فول وبيض', kcal: 520),
          mealJson('Lunch', 'الغدا: فراخ ورز وسلطة', kcal: 850),
          mealJson('Dinner', 'العشا: بيض وعيش وسلطة', kcal: 430),
        ],
    }, calories: 1800);

List<Map<String, dynamic>> _week(List<int> done) => [
      for (final (i, n) in done.indexed) {'date': '2026-12-${20 + i}', 'mealsDone': n, 'mealsPlanned': 3},
    ];

/// A small phone with large text, or an ordinary one in either theme.
enum _Screen {
  phone(390, 1, Brightness.light),
  small(320, 1.3, Brightness.light),
  dark(360, 1.3, Brightness.dark);

  final double width;
  final double textScale;
  final Brightness brightness;
  const _Screen(this.width, this.textScale, this.brightness);
}

Future<TestApiClient> _pump(WidgetTester tester, Map<String, dynamic> diet, {_Screen on = _Screen.phone}) async {
  final t = buildTestApiClient();
  t.adapter.onGet(ApiEndpoints.clientDiet('c1'), respond: (_) => t.adapter.ok(diet));
  tester.view.physicalSize = Size(on.width, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(t.apiClient)],
    child: MaterialApp(
      locale: const Locale('ar'),
      theme: ThemeData(brightness: on.brightness),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(on.textScale)),
        child: child!,
      ),
      home: const Scaffold(body: ClientDietTab(clientId: 'c1', isArabic: true)),
    ),
  ));
  await tester.pumpAndSettle();
  return t;
}

void main() {
  testWidgets('the week leads: its total, a mark a day and what to ask about', (tester) async {
    await _pump(tester, {'plan': _threeMeals(), 'lastWeek': _week([3, 2, 3, 3, 1, 3, 3])});

    expect(find.text('18 من 21 وجبة', findRichText: true), findsOneWidget);
    expect(find.text('اسأله عن الخميس: علّم على وجبة واحدة من 3'), findsOneWidget);
    expect((find.text('2/3').evaluate().length, find.text('1/3').evaluate().length), (1, 1));
    for (final day in const ['أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'النهارده']) {
      expect(find.text(day), findsOneWidget, reason: 'each mark names its own day');
    }
  });

  testWidgets('the plan: its target, today\'s meals open and every meal with its foods one tap away', (tester) async {
    await _pump(tester, {'plan': _threeMeals(), 'lastWeek': _week([3, 3, 3, 3, 3, 3, 3])});

    expect(find.text('تخسيس بأكل مصري'), findsOneWidget);
    expect(find.text('1800 سعرة · بروتين 140 جم'), findsOneWidget);
    expect(find.text('فراخ ورز وسلطة'), findsOneWidget);
    expect(find.text('850'), findsOneWidget);
    expect(find.text('فول مدمس 150 جم'), findsNothing);

    await tester.tap(find.text('كل وجبات الخطة'));
    await tester.pumpAndSettle();
    expect(find.text('فول مدمس 150 جم'), findsNWidgets(3));
  });
  _changeThePlanTests();

  testWidgets('a client with no plan: one card with one button', (tester) async {
    await _pump(tester, {'plan': null, 'lastWeek': []});

    expect(find.text('لسه مفيش خطة أكل'), findsOneWidget);
    expect(find.byKey(const Key('client-diet-give')), findsOneWidget);
    expect(find.byKey(const Key('client-diet-week')), findsNothing);
  });

  for (final screen in _Screen.values) {
    testWidgets('fits ${screen.width.toInt()} wide, text ×${screen.textScale}', (tester) async {
      await _pump(tester, {'plan': _threeMeals(), 'lastWeek': _week([3, 2, 0, 3, 1, 3, 1])}, on: screen);
      expect(tester.takeException(), isNull);
    });
  }
}

void _changeThePlanTests() {
  testWidgets('another plan can still be given in its place', (tester) async {
    await _pump(tester, {'plan': _threeMeals(), 'lastWeek': _week([3, 3, 3, 3, 3, 3, 3])});

    await tester.tap(find.byKey(const Key('client-diet-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خطة أكل جديدة بدلها'));
    await tester.pumpAndSettle();

    expect(find.text('أكتبها بنفسي'), findsOneWidget);
  });

  testWidgets('a plan given to the wrong client can be stopped, after a question', (tester) async {
    final diet = <String, dynamic>{'plan': _threeMeals(), 'lastWeek': []};
    final t = await _pump(tester, diet);
    t.adapter.onDelete(ApiEndpoints.clientDiet('c1'), respond: (_) {
      diet['plan'] = null;
      return t.adapter.ok('plan-1');
    });

    Future<void> stop(Finder answer) async {
      await tester.tap(find.byKey(const Key('client-diet-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('وقّف الخطة'));
      await tester.pumpAndSettle();
      await tester.tap(answer);
      await tester.pumpAndSettle();
    }

    await stop(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)));
    expect(find.byKey(const Key('client-diet-more')), findsOneWidget, reason: 'nothing happens without a yes');

    await stop(find.byKey(const ValueKey('stop-plan-yes')));
    expect(find.text('الخطة وقفت'), findsOneWidget);
    expect(find.byKey(const Key('client-diet-give')), findsOneWidget, reason: 'the client has no plan now');
  });
}
