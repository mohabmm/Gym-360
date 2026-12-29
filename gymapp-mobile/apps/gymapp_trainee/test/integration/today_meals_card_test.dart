import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/nutrition/diet/today_meals_card.dart';

import 'helpers/diet_day.dart';
import 'helpers/test_api_client.dart';

/// How the card is looked at: a phone's width, the text size and the theme.
class _Look {
  final double width;
  final double textScale;
  final Brightness brightness;
  final String locale;

  const _Look({this.width = 390, this.textScale = 1, this.brightness = Brightness.light, this.locale = 'ar'});
}

Future<void> _pump(WidgetTester tester, TestApiClient api, {_Look look = const _Look()}) async {
  tester.view.physicalSize = Size(look.width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => const Scaffold(body: SingleChildScrollView(child: TodayMealsCard()))),
    GoRoute(path: AppRoutes.mealPlan, builder: (_, __) => const Text('the whole plan')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(api.apiClient)],
    child: MaterialApp.router(
      routerConfig: router,
      locale: Locale(look.locale),
      theme: ThemeData(brightness: look.brightness),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(look.textScale)),
        child: child!,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Finder _next(int i) => find.byKey(Key('today-meal-next-$i'));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  group('the next meal', _nextMealTests);
  group('taking a tick back', _undoTests);
  group('longer and shorter days', _dayTests);
}

void _nextMealTests() {
  testWidgets('is open with its amounts; the button logs it and the next one opens', (tester) async {
    final day = DietDay.three(eaten: {0});
    await _pump(tester, day.api);

    expect(find.text('1 من 3 وجبات · 520 من 1800 سعرة'), findsOneWidget);
    expect(_next(1), findsOneWidget);
    expect(find.text('فراخ ورز وسلطة'), findsOneWidget);
    expect(find.text('غدا · 850 سعرة'), findsOneWidget);
    expect(find.text('فول مدمس 150 جم · عيش بلدي ½ رغيف'), findsOneWidget);
    expect(find.text('الكابتن: ابدأ بالسلطة قبل الرز'), findsOneWidget);

    await _tap(tester, 'today-meal-ate-1');

    expect(day.sent, ['POST ${ApiEndpoints.myMealDone(1)}']);
    expect(day.api.adapter.recorded.lastWhere((r) => r.method == 'POST').bodyAsMap, {'alternative': false, 'planId': 'diet-1'});
    expect(_next(2), findsOneWidget);
    expect(find.text('2 من 3 وجبات · 1370 من 1800 سعرة'), findsOneWidget);
  });

  testWidgets('its swap is logged and shown by its own name', (tester) async {
    final day = DietDay.three(eaten: {0});
    await _pump(tester, day.api);

    expect(find.text('أكلت البديل: كفتة ورز وسلطة'), findsOneWidget);
    await _tap(tester, 'today-meal-swap-1');

    expect(day.api.adapter.recorded.lastWhere((r) => r.method == 'POST').bodyAsMap, {'alternative': true, 'planId': 'diet-1'});
    expect(find.text('كفتة ورز وسلطة'), findsOneWidget);
    expect(find.text('بديل الغدا · 851 سعرة'), findsOneWidget);
    expect(find.text('فراخ ورز وسلطة'), findsNothing);
  });

  testWidgets('a later meal opens from its circle without being logged', (tester) async {
    final day = DietDay.three();
    await _pump(tester, day.api);
    expect(_next(0), findsOneWidget);

    await _tap(tester, 'today-meal-open-2');

    expect(_next(2), findsOneWidget);
    expect(_next(0), findsNothing);
    expect(day.sent, isEmpty);
  });

  testWidgets('a meal eaten out of turn stays open until it is logged, then the skipped one is next', (tester) async {
    final day = DietDay.three();
    await _pump(tester, day.api);
    await _tap(tester, 'today-meal-open-2');

    await tester.tap(find.byKey(const Key('today-meal-ate-2')));
    await tester.pump();
    expect(_next(2), findsOneWidget, reason: 'breakfast must not look like the one being logged');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
    expect(_next(0), findsOneWidget);
  });

  testWidgets('two quick taps log it once', (tester) async {
    final day = DietDay.three();
    await _pump(tester, day.api);

    await tester.tap(find.byKey(const Key('today-meal-ate-0')));
    await tester.tap(find.byKey(const Key('today-meal-ate-0')));
    await tester.pumpAndSettle();

    expect(day.sent, hasLength(1));
  });

  testWidgets('a plan the coach changed meanwhile: the member is told and today is loaded again', (tester) async {
    final day = DietDay.three()..planChanged = true;
    await _pump(tester, day.api);
    int loads() => day.api.adapter.recorded.where((r) => r.path == ApiEndpoints.myMealsToday).length;
    final before = loads();

    await _tap(tester, 'today-meal-ate-0');

    expect(find.text('الكابتن عدّل الخطة، راجع وجباتك وعلّم تاني'), findsOneWidget);
    expect(loads(), before + 1);
    expect(_next(0), findsOneWidget);
  });
}

void _undoTests() {
  testWidgets('from the snackbar right after; the meal opens again', (tester) async {
    final day = DietDay.three();
    await _pump(tester, day.api);
    await _tap(tester, 'today-meal-ate-0');
    expect(_next(1), findsOneWidget);

    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();

    expect(day.sent.last, 'DELETE ${ApiEndpoints.myMealDone(0)}');
    expect(_next(0), findsOneWidget);
  });

  testWidgets('later, from its green tick only', (tester) async {
    final day = DietDay.three(eaten: {0, 1});
    await _pump(tester, day.api);

    await tester.tap(find.text('فول وبيض'));
    await tester.pumpAndSettle();
    expect(day.sent, isEmpty, reason: 'a tap on the name must not take the meal back');

    await _tap(tester, 'today-meal-undo-0');
    expect(day.sent, ['DELETE ${ApiEndpoints.myMealDone(0)}']);
    expect(_next(0), findsOneWidget);
  });

  testWidgets('no connection: what is said is what failed, and the buttons work again', (tester) async {
    final day = DietDay.three();
    await _pump(tester, day.api);
    await _tap(tester, 'today-meal-ate-0');
    expect(find.text('اتسجلت، بالهنا والشفا'), findsOneWidget);

    day.isDown = true;
    await _tap(tester, 'today-meal-ate-1');
    expect(find.text('ماتسجلتش، جرّب تاني'), findsOneWidget);
    expect(find.text('اتسجلت، بالهنا والشفا'), findsNothing, reason: 'that was breakfast, not lunch');

    await _tap(tester, 'today-meal-undo-0');
    expect(find.text('التراجع ماتمّش، جرّب تاني'), findsOneWidget);

    day.isDown = false;
    await _tap(tester, 'today-meal-ate-1');
    expect(_next(2), findsOneWidget);
  });

  testWidgets('an answer lost on the way back: the meal is ticked and it does not say "not logged"', (tester) async {
    final day = DietDay.three()..losesAnswers = true;
    await _pump(tester, day.api);
    await _tap(tester, 'today-meal-ate-0');

    expect(find.text('اتسجلت، بالهنا والشفا'), findsOneWidget);
    expect(find.text('ماتسجلتش، جرّب تاني'), findsNothing);
    expect(_next(1), findsOneWidget);
  });

  testWidgets('the snackbar goes away by itself: tomorrow it would take back another meal', (tester) async {
    await _pump(tester, DietDay.three().api);
    await _tap(tester, 'today-meal-ate-0');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('تراجع'), findsNothing);
  });
}

void _dayTests() {
  testWidgets('five meals: the eaten ones fold into one line that opens', (tester) async {
    await _pump(tester, DietDay.five(eaten: {0, 1}).api);

    expect(find.text('أكلت وجبتين'), findsOneWidget);
    expect(find.text('فول وبيض'), findsNothing);
    expect(_next(2), findsOneWidget);

    await _tap(tester, 'today-meals-eaten');
    expect(find.text('فول وبيض'), findsOneWidget);
    expect(find.byKey(const Key('today-meal-undo-1')), findsOneWidget);
  });

  testWidgets('a full day is praised and leads back to the coach', (tester) async {
    final day = DietDay.three(eaten: {0, 1});
    await _pump(tester, day.api);
    expect(find.byKey(const Key('today-meals-full-day')), findsNothing);

    await _tap(tester, 'today-meal-ate-2');

    expect(find.text('برافو! يوم كامل على الخطة'), findsOneWidget);
    expect(find.text('الكابتن بيتابع معاك في الحصة الجاية'), findsOneWidget);
    expect(_next(2), findsNothing);
  });

  testWidgets('no calories from the coach: meals only', (tester) async {
    final day = DietDay([(dietMeal('Lunch', 'الغدا: طبق كشري صغير', 0), null)], target: 0);
    await _pump(tester, day.api);

    expect(find.text('0 من وجبة واحدة'), findsOneWidget);
    expect(find.text('غدا'), findsOneWidget);
    expect(find.textContaining('سعرة'), findsNothing);
  });

  testWidgets('the header opens the whole plan', (tester) async {
    await _pump(tester, DietDay.three().api);
    await _tap(tester, 'today-meals-open-plan');
    expect(find.text('the whole plan'), findsOneWidget);
  });

  testWidgets('no diet yet: nothing on the home page', (tester) async {
    final api = buildTestApiClient();
    api.adapter.onGet(ApiEndpoints.myMealsToday, respond: (_) => api.adapter.ok(null));
    await _pump(tester, api);
    expect(find.byKey(const Key('today-meals-card')), findsNothing);
  });

  for (final look in const [
    _Look(width: 320, textScale: 1.3),
    _Look(width: 360, textScale: 1.3, brightness: Brightness.dark),
    _Look(width: 390, textScale: 1.6, locale: 'en'),
  ]) {
    testWidgets('fits ${look.width.toInt()} wide, text ×${look.textScale}, ${look.locale}', (tester) async {
      await _pump(tester, DietDay.three(eaten: {0}).api, look: look);
      expect(tester.takeException(), isNull);
    });
  }
}
