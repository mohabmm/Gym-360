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

  Future<void> pump(WidgetTester tester, {required bool sendFails, int? pick, String refusal = 'SERVER_ERROR'}) async {
    t.adapter.onPost(ApiEndpoints.trialRecap('trial-1'),
        respond: (_) => sendFails ? t.adapter.error(500, code: refusal, message: 'boom') : t.adapter.noContent());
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
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'إرسال للعميل')).onPressed, isNull,
        reason: 'a plan without a word from the coach is not sent');
    if (pick != null) await tester.tap(find.widgetWithText(ChoiceChip, sessionsAr(pick)));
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
    expect(find.text('تم إرسال الخطة للعميل'), findsOneWidget);
  });

  testWidgets('the note and the package the coach recommends reach the desk, once', (tester) async {
    await pump(tester, sendFails: false, pick: 20);

    expect(t.onlyRequest.bodyAsMap, {'note': 'بداية قوية، ٣ مرات في الأسبوع', 'recommendedSessions': 20});
  });

  testWidgets('a failed send does not mark the row as sent', (tester) async {
    await pump(tester, sendFails: true);

    expect(find.text('اتبعتت ✓'), findsNothing);
    expect(find.text('تعذّر الإرسال، حاول مرة أخرى'), findsOneWidget);
    expect(find.text('بداية قوية، ٣ مرات في الأسبوع'), findsOneWidget, reason: 'the note is still there to send again');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'إرسال للعميل')).onPressed, isNotNull);
  });

  testWidgets('switched off for the gym meanwhile: the coach is told it was not sent', (tester) async {
    await pump(tester, sendFails: true, refusal: 'FEATURE_DISABLED:${FeatureFlagKeys.ptTrialRecap}');

    expect(find.text('ماتبعتتش: إرسال الخطة مقفول في الجيم دلوقتي.'), findsOneWidget);
    expect(find.text('اتبعتت ✓'), findsNothing);
  });
}
