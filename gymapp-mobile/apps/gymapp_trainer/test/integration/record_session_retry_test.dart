import 'package:dio/dio.dart';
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

/// A session whose answer never arrived (timeout) may have been saved. The server knows a retry
/// by its day and start time, so the retry must ask for the same slot and must not read as an
/// error, and two quick taps must not send two requests.
void main() {
  late TestApiClient t;
  late DateTime now;
  setUp(() {
    t = buildTestApiClient();
    now = DateTime(2026, 11, 20, 18, 44);
  });

  /// The first request gets no answer; the server saved it and says so to the next one.
  void timeOutOnce() {
    t.adapter.onPost(ApiEndpoints.sessionQuickLog, respond: (_) {
      if (t.adapter.recorded.where((r) => r.method == 'POST').length == 1) {
        throw DioException(requestOptions: RequestOptions(), type: DioExceptionType.receiveTimeout);
      }
      return t.adapter.ok({
        'sessionId': 'sess-1',
        'remainingSessions': 7,
        'alreadyLogged': true,
        'date': '2026-11-20',
        'startTime': '18:30:00',
      });
    });
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('log-session')));
    await tester.pumpAndSettle();
  }

  Future<void> pumpButton(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        clockProvider.overrideWithValue(() => now),
        allClientPackagesProvider.overrideWith((ref) async => const [
              SessionPackageModel(
                  id: 'pkg-1', memberId: kClientId, memberName: 'Mona Ali', totalSessions: 12, remainingSessions: 8),
            ]),
        clientDetailProvider(kClientId).overrideWith((ref) async => const ClientDetailData(
              user: UserModel(id: kClientId, email: 'mona@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member'),
            )),
        sessionPlanDaysProvider.overrideWith((ref, id) async => null),
        clientNameByIdProvider.overrideWithValue(const {}),
        isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(routes: [
          GoRoute(path: '/', builder: (_, __) => const Scaffold(body: QuickLogButton(memberId: kClientId))),
        ]),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await tester.pumpAndSettle();
    await openSheet(tester);
  }

  Future<void> tapRecord(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('record-session')));
    await tester.pumpAndSettle();
  }

  List<Object?> sentStartTimes() =>
      [for (final r in t.adapter.recorded.where((r) => r.method == 'POST')) r.bodyAsMap?['startTime']];

  testWidgets('a retry after a timeout reads as recorded once, not as an error', (tester) async {
    timeOutOnce();
    await pumpButton(tester);

    await tapRecord(tester);
    expect(find.text(ConnectionErrorText.timeout(isArabic: false)), findsOneWidget);

    await tapRecord(tester);
    expect(find.text('Session recorded ✅'), findsOneWidget);
    expect(find.textContaining('saved on the first try'), findsOneWidget);
    expect(find.text('This session is already recorded'), findsNothing);
    expect(sentStartTimes(), ['18:30:00', '18:30:00']);
  });

  testWidgets('opening the sheet again after a timeout keeps the first start time', (tester) async {
    timeOutOnce();
    await pumpButton(tester);
    await tapRecord(tester);

    // The coach closes the sheet and comes back two minutes later, in the next quarter of an hour.
    Navigator.of(tester.element(find.byKey(const ValueKey('record-session')))).pop();
    await tester.pumpAndSettle();
    now = DateTime(2026, 11, 20, 18, 46);
    await openSheet(tester);
    await tapRecord(tester);

    expect(sentStartTimes(), ['18:30:00', '18:30:00'], reason: 'another start time would log a second session');
    expect(find.text('Session recorded ✅'), findsOneWidget);
  });

  testWidgets('two quick taps send one request', (tester) async {
    t.adapter.onPost(ApiEndpoints.sessionQuickLog,
        respond: (_) => t.adapter.ok({'sessionId': 'sess-1', 'remainingSessions': 7, 'alreadyLogged': false}));
    await pumpButton(tester);

    await tester.tap(find.byKey(const ValueKey('record-session')));
    await tester.tap(find.byKey(const ValueKey('record-session')));
    await tester.pumpAndSettle();

    expect(sentStartTimes(), hasLength(1));
  });
}
