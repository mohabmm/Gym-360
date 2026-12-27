import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/coach_lists.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/core/shell_screen.dart';
import 'package:gymapp_trainer/core/widgets/refresh_on_resume.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/home/presentation/screens/trainer_home_screen.dart';
import 'package:gymapp_trainer/features/plans/data/plan_api.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/plans/presentation/client_plans_screen.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/calendar_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/recurring_session_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';

import '../integration/helpers/coach_lists_server.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

/// Pumps [page] as the Clients tab of the real shell, for a signed-in coach of a PT gym.
Future<void> _pumpInShell(WidgetTester tester, CoachListsServer server, Widget page) async {
  final overrides = [
    ...server.lists,
    featureFlagServiceProvider.overrideWithValue(BookingFlags()),
    testModeProvider.overrideWith((ref) => false),
  ];
  final container = (await tester.runAsync(() => signedInCoach(buildTestApiClient(), overrides: overrides)))!;
  addTearDown(container.dispose);
  final router = GoRouter(initialLocation: AppRoutes.clients, routes: [
    ShellRoute(
      builder: (_, __, child) => ShellScreen(child: child),
      routes: [GoRoute(path: AppRoutes.clients, builder: (_, __) => page)],
    ),
  ]);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Coming back to the app with a bad signal used to replace good lists with an error: the reload
/// failed and the page showed the failure although the last data was still there. And only Home
/// reloaded on resume, not the other tabs.
void _keepsWhatWasShownTests() {
  /// Each page that shows one of these lists, and what must stay on it: how often each text is there.
  final pages = <String, (Widget, Map<String, int>)>{
    'My clients': (const ClientRosterScreen(), {'Mona Ali': 1}),
    "Home's client list": (const Scaffold(body: PtClientsPanel()), {'Mona Ali': 1}),
    // Mona in "My clients" and on today's schedule, 37 clients in all, 58 sessions this month.
    'Home': (const TrainerHomeScreen(), {'Mona Ali': 2, '37': 1, '58': 1}),
    "the clients' plans": (const ClientPlansScreen(), {'Mona Ali': 1}),
    "the clients' packages": (const ClientPackagesScreen(), {'Mona Ali': 1}),
    'the schedule': (const CalendarScreen(), {'Mona Ali': 1, 'Sat': 1}),
    'the client picker of a weekly booking': (const RecurringSessionScreen(), {'Select a client': 1}),
  };
  for (final MapEntry(key: name, value: (page, shown)) in pages.entries) {
    testWidgets('coming back to the app with no signal keeps $name on screen', (tester) async {
      void expectShown() => shown.forEach((text, times) => expect(find.text(text), findsNWidgets(times), reason: text));
      // Long enough for the whole of Home, with small text because the test font is wider than a phone's.
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 0.8;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final server = CoachListsServer();
      await _pumpInShell(tester, server, page);
      expectShown();

      server.offline = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(server.loads.values, everyElement(2), reason: 'the shell reloads the lists on whichever tab is open');
      expectShown();
      expect(find.byType(AppErrorWidget), findsNothing);
    });
  }
}

void _failedReloadTests() {
  testWidgets('pulling down with no signal keeps the list and says the reload failed', (tester) async {
    final server = CoachListsServer();
    await _pumpInShell(tester, server, const ClientRosterScreen());

    server.offline = true;
    await tester.fling(find.text('Mona Ali'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text(ConnectionErrorText.offline(isArabic: false)), findsOneWidget);
    expect(find.byType(AppErrorWidget), findsNothing);
  });

  testWidgets('a first load that fails still shows the error with a retry', (tester) async {
    final server = CoachListsServer()..offline = true;
    await _pumpInShell(tester, server, const ClientRosterScreen());

    expect(find.byType(AppErrorWidget), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}

/// Home and "My clients" kept old numbers after the coach did something: each action reloaded
/// only some of what those screens read, and nothing reloaded when the app came back.
void main() {
  _keepsWhatWasShownTests();
  _failedReloadTests();

  late CoachListsServer server;
  setUp(() => server = CoachListsServer());

  /// A container with all the lists loaded once and kept alive, as an open screen keeps them.
  Future<ProviderContainer> loadedLists({List<Override> extra = const []}) async {
    final container = ProviderContainer(overrides: [...server.lists, ...extra]);
    addTearDown(container.dispose);
    for (final provider in coachListProviders) {
      container.listen(provider as ProviderListenable<Object?>, (_, __) {});
    }
    await container.pump();
    return container;
  }

  test('refreshCoachLists reloads everything Home and My clients read', () async {
    final container = await loadedLists();
    expect(server.loads.values, everyElement(1));

    refreshCoachLists(container.invalidate);
    await container.pump();

    expect(server.loads, CoachListsServer.everyListTwice);
  });

  test('saving a plan reloads Home\'s "no plan yet" card', () async {
    final t = buildTestApiClient();
    t.adapter.onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.ok(Samples.trainingPlan()));
    final container = await loadedLists(extra: [apiClientProvider.overrideWithValue(t.apiClient)]);

    await container.read(planApiProvider).assign(clientId: kClientId, draft: PlanDraft.blank(), startDate: DateTime(2026, 12, 1));
    await container.pump();

    expect(server.loads['plan overview'], 2);
  });

  testWidgets('coming back to the app calls onResume, leaving it does not', (tester) async {
    var resumes = 0;
    await tester.pumpWidget(RefreshOnResume(onResume: () => resumes++, child: const SizedBox()));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(resumes, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(resumes, 1);
  });

  testWidgets('pulling down on My clients reloads the packages, not the names alone', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [...server.lists, isFeatureEnabledProvider.overrideWith((ref, flag) => true)],
      child: const MaterialApp(
        locale: Locale('en'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ClientRosterScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(server.loads, {'roster': 1, 'packages': 1});

    await tester.fling(find.text('Mona Ali'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(server.loads, {'roster': 2, 'packages': 2});
  });
}
