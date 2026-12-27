import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_builder_screen.dart';

import '../../integration/helpers/test_api_client.dart';

/// One exercise of a plan as the server sends it.
Map<String, dynamic> exerciseJson(String key, String name, {int? rest = 60}) =>
    {'key': key, 'name': name, 'sets': 3, 'reps': '8-10', 'restSeconds': rest, 'rpe': 8, 'notes': 'slow'};

/// A one-week plan body: a push day of two exercises and a leg day of one.
Map<String, dynamic> planBodyJson() => {
      'schemaVersion': 1,
      'weeks': [
        {
          'week': 1,
          'days': [
            {'key': 'push', 'title': 'Push', 'exercises': [exerciseJson('p1', 'Bench press'), exerciseJson('p2', 'Dips')]},
            {'key': 'legs', 'title': 'Legs', 'exercises': [exerciseJson('l1', 'Squat')]},
          ],
        },
      ],
    };

/// Shows [page] with the plan builder one push away, on a screen tall enough for all of it.
Future<void> pumpPlanPage(WidgetTester tester, TestApiClient t, Widget page, {String locale = 'en'}) async {
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      isFeatureEnabledProvider.overrideWith((ref, flag) => false),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => page),
        GoRoute(path: AppRoutes.planBuilder, builder: (_, state) => PlanBuilderScreen(args: state.extra! as PlanBuilderArgs)),
      ]),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

/// The workout days of the plan or template last sent with [method].
List<PlanDayModel> sentDays(TestApiClient t, String method) {
  final body = t.adapter.recorded.lastWhere((r) => r.method == method).bodyAsMap!;
  final content = (body['content'] ?? body) as Map;
  return PlanDocumentModel.fromJson(Map<String, dynamic>.from(content['document'] as Map)).weeks.first.days;
}
