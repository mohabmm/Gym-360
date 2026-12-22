import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_cards.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../../exercise_progress_fixtures.dart';

class _FakeFlags implements FeatureFlagService {
  final FeatureFlags flags;
  _FakeFlags(this.flags);

  @override
  FeatureFlags get current => flags;
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => flags;
  @override
  Future<FeatureFlags> refresh() async => flags;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

FeatureFlags _ptWithout(String key) => FeatureFlags(
      values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: k != key},
      preset: 'pt_module',
      origin: FeatureFlagsOrigin.server,
    );

SessionPackageModel _package({
  String id = 'p1',
  int total = 12,
  int left = 8,
  String status = 'Active',
  bool trial = false,
}) =>
    SessionPackageModel(
      id: id,
      trainerId: 't1',
      trainerName: 'Bassem',
      totalSessions: total,
      remainingSessions: left,
      usedSessions: total - left,
      status: status,
      isTrial: trial,
    );

/// The cards over a tiny router, so a tap lands on a page that names where it went.
Widget _host(
  Widget child, {
  List<SessionPackageModel> packages = const [],
  ExerciseProgressModel? board,
  FeatureFlags? flags,
  SessionPackageModel? finishedTrial,
  Locale locale = const Locale('en'),
}) {
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => Scaffold(body: SingleChildScrollView(child: child))),
      GoRoute(
        path: AppRoutes.exerciseProgress,
        builder: (_, __) => const Scaffold(body: Text('my training page')),
        routes: [
          GoRoute(path: 'session/:sessionId', builder: (_, s) => Scaffold(body: Text('recap of ${s.pathParameters['sessionId']}'))),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_FakeFlags(flags ?? FeatureFlags.ptDefaults())),
      allPackagesProvider.overrideWith((ref) async => packages),
      myExerciseProgressProvider.overrideWith((ref) async => board ?? ExerciseProgressModel.fromJson(const {})),
      myCoachNameProvider.overrideWithValue('Bassem'),
      finishedTrialProvider.overrideWithValue(finishedTrial),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ),
  );
}

void main() {
  group('journey hero', () {
    testWidgets('an active package shows sessions left on the ring, the numbers and this week', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(), packages: [_package()], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      expect(find.text('With Coach Bassem'), findsOneWidget);
      expect(find.text('8 of 12 sessions left'), findsOneWidget);
      expect(find.byKey(const Key('journey_ring_value')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('journey_ring_value'))).data, '8');
      // Lifetime numbers: 3 sessions, 4.9 tonnes.
      expect(find.byKey(const Key('journey_stats')), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('4.9'), findsOneWidget);
      expect(find.byKey(const Key('journey_week')), findsOneWidget);
      expect(find.byKey(const Key('journey_renew')), findsNothing);
    });

    testWidgets('Arabic wording uses the right plural', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(),
          packages: [_package()], board: trialBoard(paid: true), locale: const Locale('ar')));
      await tester.pumpAndSettle();

      expect(find.text('مع كابتن Bassem'), findsOneWidget);
      expect(find.text('باقي 8 من 12 حصة'), findsOneWidget);
    });

    testWidgets('before the first session there are no numbers, only what to expect', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(), packages: [_package(left: 12)]));
      await tester.pumpAndSettle();

      expect(find.text('12 of 12 sessions left'), findsOneWidget);
      expect(find.byKey(const Key('journey_stats')), findsNothing);
      expect(find.byKey(const Key('journey_week')), findsNothing);
      expect(find.textContaining('first session'), findsOneWidget);
    });

    testWidgets('a low paid package offers to renew with the coach', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(), packages: [_package(left: 2)], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journey_renew')), findsOneWidget);
      expect(find.text('Your package is almost used up'), findsOneWidget);
      expect(find.text('Renew with Coach Bassem'), findsOneWidget);
    });

    testWidgets('with interest requests off, a low package points to the desk', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(),
          packages: [_package(left: 2)], flags: _ptWithout(FeatureFlagKeys.ptPackageInterest)));
      await tester.pumpAndSettle();

      expect(find.text('Renew your package at the desk.'), findsOneWidget);
      expect(find.text('Renew with Coach Bassem'), findsNothing);
    });

    testWidgets('a finished paid package keeps the numbers and asks to renew', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard(),
          packages: [_package(id: 'old', left: 0, status: 'Exhausted')], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      expect(find.text('Your package is finished'), findsOneWidget);
      expect(find.textContaining('3 sessions and 4.9 tonnes'), findsOneWidget);
      expect(find.byKey(const Key('journey_stats')), findsOneWidget);
      expect(find.text('Renew with Coach Bassem'), findsOneWidget);
    });

    testWidgets('a finished free trial leaves the offer to the trial card', (tester) async {
      final trial = _package(id: 'trial', total: 3, left: 0, status: 'Exhausted', trial: true);
      await tester.pumpWidget(
          _host(const JourneyHeroCard(), packages: [trial], board: trialBoard(), finishedTrial: trial));
      await tester.pumpAndSettle();

      expect(find.text('Your free sessions are done'), findsOneWidget);
      expect(find.byKey(const Key('journey_renew')), findsNothing);
    });

    testWidgets('a member with nothing yet is welcomed, never shown an empty home', (tester) async {
      await tester.pumpWidget(_host(const JourneyHeroCard()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journey_fresh')), findsOneWidget);
      expect(find.text('Welcome'), findsOneWidget);
    });

    testWidgets('fits a small phone in Arabic without overflowing', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(const JourneyHeroCard(),
          packages: [_package(left: 2)], board: trialBoard(paid: true), locale: const Locale('ar')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('latest session card', () {
    testWidgets('tells the last session: what went up, what the coach said, what is next', (tester) async {
      await tester.pumpWidget(_host(const LatestSessionCard(), packages: [_package()], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      expect(find.text('Session 3 · Push Day'), findsOneWidget);
      expect(find.text('1 new record'), findsOneWidget);
      expect(find.text('«Great energy today»'), findsOneWidget);
      expect(find.text('Next session: Add 2.5 kg on bench'), findsOneWidget);
      expect(find.textContaining('Top set: 62.5 × 10'), findsOneWidget);
    });

    testWidgets('a tap opens that session\'s recap', (tester) async {
      await tester.pumpWidget(_host(const LatestSessionCard(), packages: [_package()], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('latest_session_card')));
      await tester.pumpAndSettle();

      expect(find.text('recap of s3'), findsOneWidget);
    });

    testWidgets('renders nothing until the coach logs a session', (tester) async {
      await tester.pumpWidget(_host(const LatestSessionCard(), packages: [_package()]));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('latest_session_card')), findsNothing);
    });
  });

  group('next milestone card', () {
    testWidgets('shows how far the next round number is and opens My training', (tester) async {
      await tester.pumpWidget(_host(const NextMilestoneCard(), packages: [_package()], board: trialBoard(paid: true)));
      await tester.pumpAndSettle();

      expect(find.text('Next milestone: 5 sessions'), findsOneWidget);
      expect(find.text('2 sessions to go'), findsOneWidget);

      await tester.tap(find.byKey(const Key('next_milestone_card')));
      await tester.pumpAndSettle();
      expect(find.text('my training page'), findsOneWidget);
    });

    testWidgets('renders nothing before the first session', (tester) async {
      await tester.pumpWidget(_host(const NextMilestoneCard(), packages: [_package()]));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('next_milestone_card')), findsNothing);
    });
  });
}
