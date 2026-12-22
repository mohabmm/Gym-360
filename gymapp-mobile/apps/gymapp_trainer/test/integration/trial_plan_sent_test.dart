import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/trial_recap_widgets.dart';

import 'helpers/test_api_client.dart';

/// "Send plan" on a finished trial stayed "Send plan" after sending, so coaches sent it twice.
void main() {
  late TestApiClient t;
  setUp(() => t = buildTestApiClient());

  const trials = [
    SessionPackageModel(
        id: 'trial-1', memberId: 'm1', memberName: 'Mona Ali', totalSessions: 2, status: 'Exhausted', isTrial: true),
    SessionPackageModel(
        id: 'trial-2', memberId: 'm2', memberName: 'Omar Said', totalSessions: 2, status: 'Exhausted', isTrial: true),
  ];

  Future<void> pump(WidgetTester tester, {required bool sendFails}) async {
    t.adapter.onPost(ApiEndpoints.trialRecap('trial-1'),
        respond: (_) => sendFails ? t.adapter.error(500, code: 'SERVER_ERROR', message: 'boom') : t.adapter.noContent());
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        allClientPackagesProvider.overrideWith((ref) async => trials),
        clientNameByIdProvider.overrideWithValue(const {}),
        isFeatureEnabledProvider.overrideWith((ref, flag) => true),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: FinishedTrialsPanel()),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أرسل الخطة').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'بداية قوية، ٣ مرات في الأسبوع');
    await tester.pump();
    await tester.tap(find.text('إرسال للعميل'));
    await tester.pumpAndSettle();
  }

  testWidgets('after sending, that row says it was sent; the other row still offers Send', (tester) async {
    await pump(tester, sendFails: false);

    expect(find.byKey(const ValueKey('plan-sent-trial-1')), findsOneWidget);
    expect(find.text('اتبعتت ✓'), findsOneWidget);
    expect(find.text('أرسل الخطة'), findsOneWidget, reason: "Omar's plan was not sent");
  });

  testWidgets('a failed send does not mark the row as sent', (tester) async {
    await pump(tester, sendFails: true);

    expect(find.text('اتبعتت ✓'), findsNothing);
  });
}
