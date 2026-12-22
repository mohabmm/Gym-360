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

/// After the coach recorded a session from the client's page, the page kept the old sessions
/// list and the old "sessions left" until it was reopened.
void main() {
  late TestApiClient t;
  setUp(() => t = buildTestApiClient());

  testWidgets('recording a session reloads the client page behind the sheet', (tester) async {
    var detailLoads = 0;
    t.adapter.onPost(ApiEndpoints.sessionQuickLog,
        respond: (_) => t.adapter.ok({
              'sessionId': 'sess-1',
              'remainingSessions': 7,
              'alreadyLogged': false,
              'date': '2026-11-20',
              'startTime': '18:30:00',
            }));
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 20, 18, 40)),
        allClientPackagesProvider.overrideWith((ref) async => const [
              SessionPackageModel(
                  id: 'pkg-1', memberId: kClientId, memberName: 'Mona Ali', totalSessions: 12, remainingSessions: 8),
            ]),
        clientDetailProvider(kClientId).overrideWith((ref) async {
          detailLoads++;
          return const ClientDetailData(
            user: UserModel(id: kClientId, email: 'mona@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member'),
          );
        }),
        sessionPlanDaysProvider.overrideWith((ref, id) async => null),
        clientNameByIdProvider.overrideWithValue(const {}),
        isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => Scaffold(
              // Stands in for the client page: it keeps the client's details loaded.
              body: Consumer(builder: (_, ref, __) {
                ref.watch(clientDetailProvider(kClientId));
                return const QuickLogButton(memberId: kClientId);
              }),
            ),
          ),
        ]),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await tester.pumpAndSettle();
    expect(detailLoads, 1);

    await tester.tap(find.byKey(const ValueKey('log-session')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record-session')));
    await tester.pumpAndSettle();

    expect(t.adapter.recorded.where((r) => r.method == 'POST'), hasLength(1));
    expect(detailLoads, 2, reason: 'the sessions list and sessions left are reloaded after recording');
  });
}
