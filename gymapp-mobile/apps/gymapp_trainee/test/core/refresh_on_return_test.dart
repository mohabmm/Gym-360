import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/push_tap_navigator.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_cards.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/providers/nutrition_providers.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

/// The push service as the app shell uses it: a stream of messages and the tap that woke the app.
class _FakePushes extends Fake implements FCMService {
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  Map<String, dynamic>? _pending;

  @override
  Stream<Map<String, dynamic>> get onMessage => _messages.stream;

  @override
  Map<String, dynamic>? takePendingTap() {
    final tap = _pending;
    _pending = null;
    return tap;
  }

  void tap(String route) {
    _pending = {'_tapped': true, 'route': route};
    _messages.add(_pending!);
  }

  void arrive() => _messages.add({'type': 'session_recap'});
}

/// The app with "My sessions" loaded once, counting how many times the server is asked for it.
class _App {
  final pushes = _FakePushes();
  int sessionLoads = 0;
  late final GoRouter router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => const SizedBox()),
    GoRoute(path: '/recap', builder: (_, __) => const Text('recap')),
  ]);
  late final ProviderContainer container = ProviderContainer(overrides: [
    fcmServiceProvider.overrideWithValue(pushes),
    routerProvider.overrideWithValue(router),
    mySessionsAllProvider.overrideWith((ref) async {
      sessionLoads++;
      return const <SessionModel>[];
    }),
  ]);

  Future<void> start(WidgetTester tester, ProviderListenable<void> keptAlive) async {
    addTearDown(container.dispose);
    container.listen(mySessionsAllProvider, (_, __) {});
    container.listen(keptAlive, (_, __) {});
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('a tapped push reloads the member\'s data and opens its screen', (tester) async {
    final app = _App();
    await app.start(tester, pushTapNavigatorProvider);
    expect(app.sessionLoads, 1);

    app.pushes.tap('/recap');
    await tester.pumpAndSettle();

    expect(app.sessionLoads, 2, reason: 'the screen the push opens must not show what was loaded before it');
    expect(find.text('recap'), findsOneWidget);
  });

  testWidgets('coming back to the app reloads what the coach may have logged', (tester) async {
    final app = _App();
    await app.start(tester, refreshOnReturnProvider);

    // To the background and back, one step at a time as the system reports it.
    for (final state in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(app.sessionLoads, 1);
    for (final state in const [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();

    expect(app.sessionLoads, 2);
  });

  testWidgets('a push that arrives while the app is open reloads too', (tester) async {
    final app = _App();
    await app.start(tester, refreshOnReturnProvider);

    app.pushes.arrive();
    await tester.pumpAndSettle();

    expect(app.sessionLoads, 2);
    await tester.pump(const Duration(seconds: 15));
    expect(app.sessionLoads, 3, reason: 'once more when the package is counted');
  });
  _keptOnReturnTests();

  test('a tap that also resumes the app reloads once, and again after the gap', () {
    var now = DateTime(2026, 12, 26, 10);
    var rounds = 0;
    final refresher = MemberDataRefresher(
      (provider) => provider == liveMemberProviders.first ? rounds++ : null,
      now: () => now,
    );

    refresher.refresh();
    refresher.refresh();
    expect(rounds, 1);

    now = now.add(const Duration(seconds: 4));
    refresher.refresh();
    expect(rounds, 2);
  });
}

void _keptOnReturnTests() {
  // Each of these used to stay as it was when first loaded, for as long as the app was in memory.
  final kept = <String, ProviderOrFamily>{
    'the sessions': mySessionsAllProvider,
    "the coach's board, which a session recap is read from": myExerciseProgressProvider,
    'the plan': myPlanProvider,
    'the running packages': activePackagesProvider,
    'all packages': allPackagesProvider,
    'the journey numbers on home': journeySnapshotProvider,
    "today's date, which the food and water logs follow": nutritionTodayProvider,
  };
  for (final MapEntry(key: what, value: provider) in kept.entries) {
    test('$what: asked for again on a push or on coming back', () {
      final reloaded = <ProviderOrFamily>[];

      MemberDataRefresher(reloaded.add).refresh();

      expect(reloaded, contains(provider));
    });
  }
}
