import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';

import 'helpers/test_api_client.dart';

/// What the coach reads before and after recording a session: the numbers have to be the client's
/// real balance with this coach, and the next steps only the ones this gym has.
const _trial = SessionPackageModel(
    id: 'free', memberId: kClientId, memberName: 'Mona Ali', totalSessions: 2, remainingSessions: 1, isTrial: true);
const _paid = SessionPackageModel(id: 'paid', memberId: kClientId, totalSessions: 12, remainingSessions: 12);
const _usedUp = SessionPackageModel(id: 'old', memberId: kClientId, totalSessions: 8);
const _someoneElses = SessionPackageModel(
    id: 'omar', memberId: 'client-2', memberName: 'Omar Said', totalSessions: 10, remainingSessions: 3);

const _allFlags = [
  FeatureFlagKeys.ptExerciseProgress,
  FeatureFlagKeys.ptProgressMeasurements,
  FeatureFlagKeys.ptVoiceSessionLog,
];

late TestApiClient t;

/// Opens "Log session" for the client, whose packages are [packages], in a gym with [flags] on.
Future<void> _open(WidgetTester tester, List<SessionPackageModel> packages, {List<String> flags = _allFlags}) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (_, __) => const Scaffold(body: QuickLogButton(memberId: kClientId)))],
  );
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      clockProvider.overrideWithValue(() => DateTime(2026, 11, 20, 18, 30)),
      allClientPackagesProvider.overrideWith((ref) async => packages),
      clientNameByIdProvider.overrideWithValue(const {}),
      sessionPlanDaysProvider.overrideWith((ref, id) async => null),
      isFeatureEnabledProvider.overrideWith((ref, flag) => flags.contains(flag)),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('log-session')));
  await tester.pumpAndSettle();
}

Future<void> _record(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('record-session')));
  await tester.pumpAndSettle();
}

void _serverAnswers({int left = 12}) => t.adapter.onPost(ApiEndpoints.sessionQuickLog,
    respond: (_) => t.adapter.ok({'sessionId': 'sess-1', 'remainingSessions': left, 'alreadyLogged': false}));

void main() {
  setUp(() => t = buildTestApiClient());

  testWidgets('a client with a free session and a paid package: the sheet counts both, as the server does', (tester) async {
    _serverAnswers();
    await _open(tester, const [_trial, _paid]);

    expect(find.text('متبقي 13 من 14 ← 12 بعد هذه الحصة'), findsOneWidget);
    expect(find.byType(TrialBadge), findsNothing, reason: 'the client already pays');
    await _record(tester);
    expect(find.textContaining('متبقي 12 حصة'), findsOneWidget);
  });

  testWidgets('only a free session left: the sheet says it is a trial and what is left after it', (tester) async {
    await _open(tester, const [_trial]);

    expect(find.text('متبقي 1 من 2 ← 0 بعد هذه الحصة'), findsOneWidget);
    expect(find.byType(TrialBadge), findsOneWidget);
  });

  testWidgets("a used-up package or another client's package is never the one on the sheet", (tester) async {
    await _open(tester, const [_someoneElses, _usedUp, _paid]);

    expect(find.text('متبقي 12 من 12 ← 11 بعد هذه الحصة'), findsOneWidget);
    expect(find.text('Omar Said'), findsNothing);
  });

  // The desk took the last session back, or another phone used it, after this page was loaded.
  testWidgets('a client whose sessions ran out meanwhile: the coach reads that reason, and nothing is recorded', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionQuickLog,
        respond: (_) => t.adapter.error(400,
            code: 'Scheduling.NoSessionsRemaining', message: 'This client has no sessions left in their package.'));
    await _open(tester, const [_paid]);
    await _record(tester);

    expect(find.text('لا توجد حصص متبقية في الباقة'), findsOneWidget);
    expect(find.text('تعذّر تسجيل الحصة، حاول مرة أخرى'), findsNothing, reason: 'trying again would never work');
    expect(find.byKey(const ValueKey('record-session')), findsOneWidget, reason: 'still on the sheet, not "recorded"');
  });

  for (final flag in _allFlags) {
    testWidgets('after recording, only what this gym has is offered: $flag', (tester) async {
      _serverAnswers();
      await _open(tester, const [_paid], flags: [flag]);
      await _record(tester);

      final offered = [
        for (final key in const ['next-exercises', 'next-measurements', 'next-voice-note'])
          if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) key
      ];
      expect(offered, [
        switch (flag) {
          FeatureFlagKeys.ptExerciseProgress => 'next-exercises',
          FeatureFlagKeys.ptProgressMeasurements => 'next-measurements',
          _ => 'next-voice-note',
        }
      ]);
    });
  }
}
