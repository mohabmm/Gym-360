import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/plan/presentation/my_plan_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_day_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_today_card.dart';
import 'package:gymapp_trainee/features/plan/presentation/trainee_plan_strings.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../features/plan/plan_fixtures.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/mock_http_adapter.dart';
import 'helpers/test_api_client.dart';

class _PtFlags implements FeatureFlagService {
  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async => current;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

class _SignedIn extends AuthNotifier {
  @override
  Future<AuthState> build() async =>
      AuthState(status: AuthStatus.authenticated, user: UserModel.fromJson(Samples.user()), currentGymId: 'gym-1');
}

class _Harness {
  final TestApiClient api = buildTestApiClient();
  bool online = true;

  /// [answer] is what the server sends for the plan; by default a plan.
  _Harness({dynamic Function(MockHttpAdapter adapter)? answer}) {
    api.adapter.onGet(ApiEndpoints.myPlan, respond: (_) {
      if (!online) throw const SocketException('offline');
      return answer?.call(api.adapter) ?? api.adapter.ok(myPlanJson());
    });
  }

  List<RecordedRequest> get uploads => api.adapter.recorded.where((r) => r.method != 'GET').toList();

  Future<void> pump(WidgetTester tester, {String locale = 'ar'}) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: SingleChildScrollView(child: PlanTodayCard()))),
      GoRoute(
        path: PlanRoutes.plan,
        builder: (_, __) => const MyPlanScreen(),
        routes: [GoRoute(path: 'day/:dayKey', builder: (_, s) => PlanDayScreen(dayKey: s.pathParameters['dayKey']!))],
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api.apiClient),
        authProvider.overrideWith(_SignedIn.new),
        featureFlagServiceProvider.overrideWithValue(_PtFlags()),
        myPlanCacheProvider.overrideWithValue(MemoryMyPlanCache()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: Locale(locale),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Lets the mocked network answer: an HTTP call alone schedules no frame.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  testWidgets('Arabic home card shows today\'s day and its exercises, with no way to start it alone', (tester) async {
    final h = _Harness();
    await h.pump(tester);

    expect(find.text('حصتك الجاية مع الكابتن'), findsOneWidget);
    expect(find.textContaining('تمرين النهارده'), findsNothing);
    expect(find.text('الأسبوع 1 · اليوم أ'), findsOneWidget);
    expect(find.text('سكوات · Plank'), findsOneWidget);
    expect(find.text('الأسبوع ده: 0 من 2'), findsOneWidget);
    expect(find.text('ابدأ التمرين'), findsNothing);
    expect(find.byKey(const Key('plan-start-workout')), findsNothing);
    expect(h.uploads, isEmpty);
  });

  // «تمرين» is an exercise on this card ("6 exercises"), so progress is counted in sessions; and a
  // finished plan has no next session to announce above "you finished the whole plan".
  for (final (locale, title, done) in const [
    ('ar', 'خطتك مع الكابتن', 'خلّصت 4 من 4 حصص'),
    ('en', 'Your plan with your coach', '4 of 4 sessions done'),
  ]) {
    testWidgets('a finished plan ($locale) is titled as the plan and counts sessions done', (tester) async {
      final h = _Harness(answer: (a) => a.ok(myPlanJson(nextDayKey: null, lastDoneIndex: 3)));
      await h.pump(tester, locale: locale);

      expect(find.text(title), findsOneWidget);
      expect(find.text(const TraineePlanStrings(true).nextWithCoach), findsNothing);
      expect(find.text(const TraineePlanStrings(false).nextWithCoach), findsNothing);
      expect(find.text(done), findsOneWidget);
    });
  }

  testWidgets('Exercise details opens the day read-only: what to do, nothing to tick or save', (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.byKey(const Key('plan-see-exercises')));
    await tester.pumpAndSettle();

    expect(find.byType(PlanDayScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-day-exercise-e-squat-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-day-exercise-e-plank-1')), findsOneWidget);
    expect(find.textContaining('آخر مرة: 40 كجم'), findsOneWidget);
    expect(find.byKey(const Key('plan-day-coach-note')), findsOneWidget);
    expect(find.byType(TextField), findsNothing, reason: 'no weights or reps to type');
    expect(find.byKey(const Key('plan-finish-workout')), findsNothing);
    expect(find.byKey(const Key('set-tick-e-squat-1-1')), findsNothing);
    expect(h.uploads, isEmpty);
  });

  testWidgets('every day in My plan opens read-only', (tester) async {
    final h = _Harness();
    await h.pump(tester, locale: 'en');
    final router = GoRouter.of(tester.element(find.byType(PlanTodayCard)));
    router.push(PlanRoutes.plan);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('plan-day-w1b')));
    await tester.pumpAndSettle();

    expect(find.byType(PlanDayScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-day-exercise-e-push-1')), findsOneWidget);
    expect(find.text('Your coach logs the session with you. This is so you know what is coming.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  // The server answers `data: null` for a member without a plan. The shared client hands that
  // over as the whole envelope today and as null once it is fixed: both are "no plan yet".
  for (final (shape, answer) in <(String, dynamic Function(MockHttpAdapter))>[
    ('data: null in the envelope', (a) => a.ok(null)),
    ('an empty answer', (a) => a.okRaw(null)),
  ]) {
    testWidgets('a member with no plan ($shape) sees "no plan yet", not a load error', (tester) async {
      final h = _Harness(answer: answer);
      await h.pump(tester);
      expect(find.byKey(const Key('plan-today-card')), findsNothing);

      GoRouter.of(tester.element(find.byType(PlanTodayCard))).push(PlanRoutes.plan);
      await h.settle(tester);

      expect(find.text('مدربك لسه ما بعتلكش خطة'), findsOneWidget);
      expect(find.text('مش قادرين نجيب خطتك دلوقتي'), findsNothing);
    });
  }

  testWidgets('pulling down on "no plan yet" asks again and shows the plan the coach just sent', (tester) async {
    var sent = false;
    final h = _Harness(answer: (a) => sent ? a.ok(myPlanJson()) : a.ok(null));
    await h.pump(tester);
    GoRouter.of(tester.element(find.byType(PlanTodayCard))).push(PlanRoutes.plan);
    await h.settle(tester);

    sent = true;
    await tester.drag(find.byKey(const Key('plan-empty')), const Offset(0, 400));
    await h.settle(tester);

    expect(find.text('مدربك لسه ما بعتلكش خطة'), findsNothing);
    expect(find.byKey(const Key('plan-day-w1a')), findsOneWidget);
  });

  testWidgets('every exercise shows its demo; tapping opens the big loop with the coach notes', (tester) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(find.byKey(const Key('plan-see-exercises')));
    await tester.pumpAndSettle();
    final demos = tester.widgetList<ExerciseMediaView>(find.byType(ExerciseMediaView)).toList();
    expect(demos.first.url, '/media/exercises/goblet-squat.webp');

    await tester.tap(find.byKey(const ValueKey('exercise-demo-e-squat-1')));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseMediaView), findsNWidgets(demos.length + 1), reason: 'the sheet adds the large one');
  });
}
