import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/trial_recap_widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/test_api_client.dart';

/// "Send plan" on a finished trial stayed "Send plan" after sending, so coaches sent it twice; and
/// asked again the next day with an empty form, so the client lost what was written first.
void main() {
  late TestApiClient t;

  /// What the server says was sent; null = an older server that does not know the question.
  List<Map<String, Object>>? sentBefore;

  /// How many sessions the gym's own packages have.
  late List<int> sold;

  setUpAll(() => initializeDateFormatting('ar'));
  setUp(() {
    sentBefore = [];
    sold = [8, 12, 20];
    t = buildTestApiClient();
    t.adapter
      ..onGet(ApiEndpoints.sentTrialRecaps,
          respond: (_) => sentBefore == null ? t.adapter.error(404) : t.adapter.ok(sentBefore))
      ..onGet(ApiEndpoints.packageTemplates,
          respond: (_) => t.adapter.ok([for (final n in sold) {'sessionCount': n, 'isActive': true}]));
  });

  const trials = [
    SessionPackageModel(
        id: 'trial-1', memberId: 'm1', memberName: 'Mona Ali', totalSessions: 2, status: 'Exhausted', isTrial: true),
    SessionPackageModel(
        id: 'trial-2', memberId: 'm2', memberName: 'Omar Said', totalSessions: 2, status: 'Exhausted', isTrial: true),
  ];

  Future<void> open(WidgetTester tester, {bool sendFails = false, String refusal = 'SERVER_ERROR'}) async {
    t.adapter.onPost(ApiEndpoints.trialRecap('trial-1'),
        respond: (_) => sendFails ? t.adapter.error(500, code: refusal, message: 'boom') : t.adapter.noContent());
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(t.apiClient),
        secureStorageProvider.overrideWithValue(t.storage),
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 18)),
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
    // What was sent is asked for first; nothing moves on the screen meanwhile.
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, {required bool sendFails, int? pick, String refusal = 'SERVER_ERROR'}) async {
    await open(tester, sendFails: sendFails, refusal: refusal);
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
    expect(find.text('اتبعتت 26 ديسمبر'), findsOneWidget);
    expect(find.text('أرسل الخطة'), findsOneWidget, reason: "Omar's plan was not sent");
    expect(find.text('تم إرسال الخطة للعميل'), findsOneWidget);
  });

  testWidgets('the note and the package the coach recommends reach the desk, once', (tester) async {
    await pump(tester, sendFails: false, pick: 20);

    expect(t.sent('POST', ApiEndpoints.trialRecap('trial-1')).single.bodyAsMap, {'note': 'بداية قوية، ٣ مرات في الأسبوع', 'recommendedSessions': 20});
  });

  testWidgets('a failed send does not mark the row as sent', (tester) async {
    await pump(tester, sendFails: true);

    expect(find.text('اتبعتت 26 ديسمبر'), findsNothing);
    expect(find.text('تعذّر الإرسال، حاول مرة أخرى'), findsOneWidget);
    expect(find.text('بداية قوية، ٣ مرات في الأسبوع'), findsOneWidget, reason: 'the note is still there to send again');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'إرسال للعميل')).onPressed, isNotNull);
  });

  testWidgets('switched off for the gym meanwhile: the coach is told it was not sent', (tester) async {
    await pump(tester, sendFails: true, refusal: 'FEATURE_DISABLED:${FeatureFlagKeys.ptTrialRecap}');

    expect(find.text('ماتبعتتش: إرسال الخطة مقفول في الجيم دلوقتي.'), findsOneWidget);
    expect(find.text('اتبعتت 26 ديسمبر'), findsNothing);
  });

  testWidgets('the next day the row says when it was sent, and opens what was written to correct it', (tester) async {
    sentBefore = [
      {'packageId': 'trial-1', 'memberId': 'm1', 'note': 'بداية قوية', 'recommendedSessions': 20, 'sentAt': '2026-12-25T15:00:00Z'},
    ];
    await open(tester);
    expect(find.text('أرسل الخطة'), findsOneWidget, reason: "only Omar's is still to send");

    await tester.tap(find.text('اتبعتت 25 ديسمبر'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-sent-on')), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '20 حصة')).selected, isTrue);
    await tester.enterText(find.byType(TextField), 'بداية قوية جدًا');
    await tester.pump();
    await tester.tap(find.text('احفظ التعديل'));
    await tester.pumpAndSettle();

    expect(t.sent('POST', ApiEndpoints.trialRecap('trial-1')).single.bodyAsMap,
        {'note': 'بداية قوية جدًا', 'recommendedSessions': 20});
    expect(find.text('اتبعتت 25 ديسمبر'), findsOneWidget, reason: 'the same plan, corrected');
  });

  testWidgets('what was sent could not load: no "send" that would go over it', (tester) async {
    t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.sentTrialRecaps, respond: (_) => t.adapter.error(500));
    await open(tester);

    expect(find.text('أرسل الخطة'), findsNothing);
    expect(find.text('حمّل الخطة تاني'), findsNWidgets(2));
  });

  testWidgets('a gym on an older version still sends', (tester) async {
    sentBefore = null;
    await pump(tester, sendFails: false);

    expect(find.text('اتبعتت 26 ديسمبر'), findsOneWidget);
  });

  testWidgets('the coach suggests from what the gym sells, and from the usual sizes when it sells nothing yet', (tester) async {
    sold = [10, 24, 10];
    await open(tester);
    await tester.tap(find.text('أرسل الخطة').first);
    await tester.pumpAndSettle();
    List<String> sizes() => [for (final c in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip))) (c.label as Text).data!];
    expect(sizes(), ['10 حصص', '24 حصة']);
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '10 حصص')).selected, isTrue);

    sold = [];
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    await tester.tap(find.text('أرسل الخطة').first);
    await tester.pumpAndSettle();
    expect(sizes(), contains('16 حصة'));
  });
}
