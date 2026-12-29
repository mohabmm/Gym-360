import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/finished_packages.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';

/// A paid client who used the whole package dropped off the coach's home, and their page still
/// offered "Log session", which only failed after submit.
const _finishedPaid =
    SessionPackageModel(id: 'p1', memberId: 'm1', memberName: 'Mona Ali', totalSessions: 12, status: 'Exhausted');
const _active =
    SessionPackageModel(id: 'p2', memberId: 'm2', memberName: 'Omar Said', totalSessions: 12, remainingSessions: 5);
const _finishedTrial = SessionPackageModel(
    id: 'p3', memberId: 'm3', memberName: 'Sara Adel', totalSessions: 2, status: 'Exhausted', isTrial: true);

Future<void> _pump(WidgetTester tester, Widget child,
    {String locale = 'ar', List<SessionPackageModel> packages = const [_finishedPaid, _active, _finishedTrial]}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      allClientPackagesProvider.overrideWith((ref) async => packages),
      clientNameByIdProvider.overrideWithValue(const {}),
      sessionPlanDaysProvider.overrideWith((ref, id) async => null),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('sessions left: active, finished paid, finished trial, renewed and unknown', () {
    const all = [_finishedPaid, _active, _finishedTrial];
    expect(sessionsLeftFor(all, 'm1'), ClientSessionsLeft.finishedPaid);
    expect(sessionsLeftFor(all, 'm2'), ClientSessionsLeft.some);
    expect(sessionsLeftFor(all, 'm3'), ClientSessionsLeft.finishedTrial);
    expect(sessionsLeftFor(all, 'nobody'), ClientSessionsLeft.unknown);
    expect(sessionsLeftFor(null, 'm1'), ClientSessionsLeft.unknown, reason: 'packages still loading');
    // Renewed at the desk: the old finished package no longer counts.
    const renewed = SessionPackageModel(id: 'p9', memberId: 'm1', totalSessions: 12, remainingSessions: 12);
    expect(sessionsLeftFor([...all, renewed], 'm1'), ClientSessionsLeft.some);
  });
  _cancelledRestTests();

  testWidgets('finished package: the log button is off and says no sessions are left', (tester) async {
    await _pump(tester, const QuickLogButton(memberId: 'm1'));

    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('log-session')));
    expect(button.onPressed, isNull);
    expect(find.text('مفيش حصص متبقية'), findsOneWidget);
    expect(find.text('سجّل حصة'), findsNothing);
  });

  testWidgets('sessions left: the log button still records', (tester) async {
    await _pump(tester, const QuickLogButton(memberId: 'm2'));

    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('log-session'))).onPressed, isNotNull);
    expect(find.text('سجّل حصة'), findsOneWidget);
  });
  _noticeTests();

  testWidgets('home lists paid clients whose package finished, not trials or active ones', (tester) async {
    await _pump(tester, const FinishedPackagesPanel());

    expect(find.text('باقات خلصت'), findsOneWidget);
    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text('Omar Said'), findsNothing);
    expect(find.text('Sara Adel'), findsNothing, reason: 'finished trials have their own card');
  });
}

void _cancelledRestTests() {
  group('a package whose rest the desk cancelled', () {
    final cancelled = SessionPackageModel(
        id: 'c1', memberId: 'm1', totalSessions: 10, status: 'Cancelled', cancelledSessions: 7, cancelledAt: DateTime(2020, 12, 29));
    final undone = SessionPackageModel(
        id: 'c2', memberId: 'm1', totalSessions: 10, status: 'Cancelled', cancelledSessions: 10, cancelledAt: DateTime(2020, 12, 29));

    test('is not a finished one to renew, and logging is off', () {
      expect(sessionsLeftFor([cancelled], 'm1'), ClientSessionsLeft.cancelled);
      expect(hasNothingToTrain(ClientSessionsLeft.cancelled), isTrue);
    });

    test('gives way to the package sold after it', () {
      const next = SessionPackageModel(id: 'n', memberId: 'm1', totalSessions: 12, remainingSessions: 12);
      expect(sessionsLeftFor([next, cancelled], 'm1'), ClientSessionsLeft.some);
    });

    test('before its first session counts as never sold', () {
      expect(sessionsLeftFor([undone], 'm1'), ClientSessionsLeft.unknown);
      expect(sessionsLeftFor([undone, _finishedPaid], 'm1'), ClientSessionsLeft.finishedPaid);
    });

    testWidgets('says on the client page what was cancelled', (tester) async {
      await _pump(tester, const PackageFinishedNotice(memberId: 'm1'), packages: [cancelled]);

      expect(find.textContaining('اتلغى الباقي · 7 حصص'), findsOneWidget);
      expect(find.textContaining('محسوبة زي ما هي'), findsOneWidget);
      expect(find.textContaining('للتجديد'), findsNothing);
    });

    testWidgets('is not on the home list of clients to renew', (tester) async {
      await _pump(tester, const FinishedPackagesPanel(), packages: [cancelled]);

      expect(find.text('باقات خلصت'), findsNothing);
    });
  });
}

void _noticeTests() {
  testWidgets('client page notice tells the coach to send the client to the desk', (tester) async {
    await _pump(tester, const PackageFinishedNotice(memberId: 'm1'));
    expect(find.text('الباقة خلصت، كلّم الاستقبال للتجديد'), findsOneWidget);

    await _pump(tester, const PackageFinishedNotice(memberId: 'm3'), locale: 'en');
    expect(find.textContaining('free trial sessions are used up'), findsOneWidget);

    await _pump(tester, const PackageFinishedNotice(memberId: 'm2'));
    expect(find.byKey(const ValueKey('package-finished-notice')), findsNothing);
  });

  testWidgets('after the desk renews, Refresh on the notice brings the log button back', (tester) async {
    var renewed = false;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        allClientPackagesProvider.overrideWith((ref) async => [
              _finishedPaid,
              if (renewed) const SessionPackageModel(id: 'p9', memberId: 'm1', totalSessions: 12, remainingSessions: 12),
            ]),
        clientNameByIdProvider.overrideWithValue(const {}),
        sessionPlanDaysProvider.overrideWith((ref, id) async => null),
      ],
      child: const MaterialApp(
        home: Scaffold(
          body: Column(children: [PackageFinishedNotice(memberId: 'm1'), QuickLogButton(memberId: 'm1')]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('log-session'))).onPressed, isNull);

    renewed = true;
    await tester.tap(find.byKey(const ValueKey('package-finished-refresh')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('package-finished-notice')), findsNothing);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('log-session'))).onPressed, isNotNull);
  });
}
