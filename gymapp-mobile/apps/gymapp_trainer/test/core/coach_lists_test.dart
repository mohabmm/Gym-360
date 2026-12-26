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
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainer/features/home/presentation/providers/trainer_dashboard_provider.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/data/plan_api.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';

import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

const _offline = ApiException(message: 'Failed host lookup: api.gym-365.com', errorCode: ConnectionErrorText.networkCode);
const _mona = ClientSummary(
  user: UserModel(id: kClientId, email: 'm@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member'),
);
const _monaPackage =
    SessionPackageModel(id: 'pkg-1', memberId: kClientId, memberName: 'Mona Ali', totalSessions: 10, remainingSessions: 4);

/// The coach's lists as the server gives them, until the phone loses its signal.
class _Server {
  bool offline = false;
  int packageLoads = 0;

  Future<T> _answer<T>(T value) async => offline ? throw _offline : value;

  List<Override> get lists => [
        clientRosterProvider.overrideWith((ref) => _answer(const [_mona])),
        allClientPackagesProvider.overrideWith((ref) {
          packageLoads++;
          return _answer(const [_monaPackage]);
        }),
        trainerDashboardProvider.overrideWith((ref) => _answer(const TrainerDashboardData())),
        coachPlanOverviewProvider.overrideWith((ref) => _answer(const CoachPlanOverview())),
        upcomingSessionsProvider.overrideWith((ref) => _answer(const <SessionModel>[])),
        unreadNotificationCountProvider.overrideWith((ref) => _answer(0)),
      ];
}

/// Pumps [page] as the Clients tab of the real shell, for a signed-in coach of a PT gym.
Future<void> _pumpInShell(WidgetTester tester, _Server server, Widget page) async {
  final overrides = [...server.lists, featureFlagServiceProvider.overrideWithValue(PtFlags())];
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
void _badSignalTests() {
  final pages = <(String, Widget)>[
    ('My clients', const ClientRosterScreen()),
    ("Home's client list", const Scaffold(body: PtClientsPanel())),
  ];
  for (final (name, page) in pages) {
    testWidgets('coming back to the app with no signal keeps $name on screen', (tester) async {
      final server = _Server();
      await _pumpInShell(tester, server, page);
      expect(find.text('Mona Ali'), findsOneWidget);

      server.offline = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(server.packageLoads, 2, reason: 'the shell reloads the lists on whichever tab is open');
      expect(find.text('Mona Ali'), findsOneWidget);
      expect(find.byType(AppErrorWidget), findsNothing);
    });
  }

  testWidgets('pulling down with no signal keeps the list and says the reload failed', (tester) async {
    final server = _Server();
    await _pumpInShell(tester, server, const ClientRosterScreen());

    server.offline = true;
    await tester.fling(find.text('Mona Ali'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text(ConnectionErrorText.offline(isArabic: false)), findsOneWidget);
    expect(find.byType(AppErrorWidget), findsNothing);
  });

  testWidgets('a first load that fails still shows the error with a retry', (tester) async {
    final server = _Server()..offline = true;
    await _pumpInShell(tester, server, const ClientRosterScreen());

    expect(find.byType(AppErrorWidget), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}

/// Home and "My clients" kept old numbers after the coach did something: each action reloaded
/// only some of what those screens read, and nothing reloaded when the app came back.
void main() {
  _badSignalTests();

  late Map<String, int> loads;
  setUp(() => loads = {});

  T counted<T>(String name, T value) {
    loads[name] = (loads[name] ?? 0) + 1;
    return value;
  }

  // Every provider Home and "My clients" read, each counting how often it loads.
  List<Override> countingLists() => [
        trainerDashboardProvider.overrideWith((ref) async => counted('dashboard', const TrainerDashboardData())),
        allClientPackagesProvider.overrideWith((ref) async => counted('packages', const <SessionPackageModel>[])),
        clientRosterProvider.overrideWith((ref) async => counted('roster', const [
              ClientSummary(user: UserModel(id: kClientId, email: 'm@example.com', firstName: 'Mona', lastName: 'Ali', role: 'Member')),
            ])),
        coachPlanOverviewProvider.overrideWith((ref) async => counted('plan overview', const CoachPlanOverview())),
        upcomingSessionsProvider.overrideWith((ref) async => counted('upcoming', const <SessionModel>[])),
        unreadNotificationCountProvider.overrideWith((ref) async => counted('unread', 0)),
      ];

  const everyList = {'dashboard': 2, 'packages': 2, 'roster': 2, 'plan overview': 2, 'upcoming': 2, 'unread': 2};

  /// A container with all the lists loaded once and kept alive, as an open screen keeps them.
  Future<ProviderContainer> loadedLists({List<Override> extra = const []}) async {
    final container = ProviderContainer(overrides: [...countingLists(), ...extra]);
    addTearDown(container.dispose);
    for (final provider in coachListProviders) {
      container.listen(provider as ProviderListenable<Object?>, (_, __) {});
    }
    await container.pump();
    return container;
  }

  test('refreshCoachLists reloads everything Home and My clients read', () async {
    final container = await loadedLists();
    expect(loads.values, everyElement(1));

    refreshCoachLists(container.invalidate);
    await container.pump();

    expect(loads, everyList);
  });

  test('saving a plan reloads Home\'s "no plan yet" card', () async {
    final t = buildTestApiClient();
    t.adapter.onPost(ApiEndpoints.trainingPlans, respond: (_) => t.adapter.ok(_planJson));
    final container = await loadedLists(extra: [apiClientProvider.overrideWithValue(t.apiClient)]);

    await container.read(planApiProvider).assign(clientId: kClientId, draft: PlanDraft.blank(), startDate: DateTime(2026, 12, 1));
    await container.pump();

    expect(loads['plan overview'], 2);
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
      overrides: [...countingLists(), isFeatureEnabledProvider.overrideWith((ref, flag) => true)],
      child: const MaterialApp(
        locale: Locale('en'),
        supportedLocales: [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ClientRosterScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(loads, {'roster': 1, 'packages': 1});

    await tester.fling(find.text('Mona Ali'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(loads, {'roster': 2, 'packages': 2});
  });
}

const _planJson = {
  'summary': {
    'id': 'plan-1',
    'traineeId': kClientId,
    'trainerId': kTrainerId,
    'name': 'Full body',
    'goal': 'GeneralFitness',
    'durationWeeks': 1,
    'daysPerWeek': 1,
    'workoutCount': 1,
    'startDate': '2026-12-01',
    'status': 'Active',
    'version': 1,
    'updatedAt': '2026-12-01T08:00:00Z',
  },
  'document': {'schemaVersion': 1, 'weeks': <Object>[]},
};
