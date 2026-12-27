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
import 'package:gymapp_trainee/features/progress/presentation/widgets/session_recap_actions.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../../exercise_progress_fixtures.dart';
import 'journey_fixtures.dart';

/// The plan the coach sent after the trial.
final _trialPlan = TrialRecapModel(
  packageId: 'trial',
  trainerId: 't1',
  trainerName: 'Bassem',
  note: 'Strong start, 3x a week.',
  recommendedSessions: 12,
  sentAt: DateTime(2026, 11, 13),
  trialFinished: true,
);

/// What the member has when a card is shown: packages, the coach's board, flags and language.
class _Scene {
  final List<SessionPackageModel> packages;
  final ExerciseProgressModel? board;
  final FakeFlags? flags;
  final Locale locale;

  /// Set when the packages request fails.
  final ApiException? loadError;

  /// Nothing logged yet.
  const _Scene(this.packages, {this.flags})
      : board = null,
        locale = const Locale('en'),
        loadError = null;

  /// A paying member with three logged sessions.
  _Scene.trained(this.packages, {this.locale = const Locale('en')})
      : board = trialBoard(paid: true),
        flags = null,
        loadError = null;

  /// The same member when the packages could not be loaded.
  _Scene.packagesNotLoaded()
      : packages = const [],
        board = trialBoard(paid: true),
        flags = null,
        locale = const Locale('en'),
        loadError = const ApiException(message: 'Server error', statusCode: 500);

  Future<List<SessionPackageModel>> _loadPackages() async {
    final error = loadError;
    if (error != null) throw error;
    return packages;
  }

  /// [card] over a tiny router, so a tap lands on a page that names where it went.
  Future<void> show(WidgetTester tester, Widget card) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => Scaffold(body: SingleChildScrollView(child: card))),
      GoRoute(
        path: AppRoutes.exerciseProgress,
        builder: (_, __) => const Scaffold(body: Text('my training page')),
        routes: [
          GoRoute(path: 'session/:sessionId', builder: (_, s) => Scaffold(body: Text('recap of ${s.pathParameters['sessionId']}'))),
        ],
      ),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        featureFlagServiceProvider.overrideWithValue(flags ?? FakeFlags()),
        allPackagesProvider.overrideWith((ref) => _loadPackages()),
        myExerciseProgressProvider.overrideWith((ref) async => board ?? ExerciseProgressModel.fromJson(const {})),
        myCoachNameProvider.overrideWithValue('Bassem'),
        myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
        activePackagesProvider.overrideWith((ref) async => packages.where((p) => p.status == 'Active').toList()),
        myTrialRecapProvider.overrideWith((ref) async => _trialPlan),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await tester.pumpAndSettle();
  }
}

void main() {
  group('journey hero: a running package', _activeHeroTests);
  group('journey hero: time to renew', _renewHeroTests);
  group('journey hero: a new member', _freshHeroTests);
  group('journey hero: packages not loaded', _notLoadedHeroTests);
  group('latest session card', _latestSessionTests);
  group('next milestone card', _milestoneTests);
}

void _activeHeroTests() {
  testWidgets('shows who the coach is and the sessions left, on the ring too', (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const JourneyHeroCard());

    expectTexts(['With Coach Bassem', '8 of 12 sessions left']);
    expect(tester.widget<Text>(find.byKey(const Key('journey_ring_value'))).data, '8');
    expectNoKeys(['journey_renew']);
  });

  testWidgets('shows the lifetime numbers and this week', (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const JourneyHeroCard());

    // 3 sessions, 4.9 tonnes.
    expectTexts(['3', '4.9', 'coached sessions', 'tonnes lifted', 'This week']);
    expectKeys(['journey_stats', 'journey_week']);
  });

  testWidgets('Arabic wording uses the right plural', (tester) async {
    await _Scene.trained([runningPackage], locale: const Locale('ar')).show(tester, const JourneyHeroCard());

    expectTexts(['مع كابتن Bassem', 'باقي 8 من 12 حصة', 'حصص مع الكابتن']);
  });

  testWidgets('before the first session there are no numbers, only what to expect', (tester) async {
    await _Scene([runningPackage.copyWith(remainingSessions: 12)]).show(tester, const JourneyHeroCard());

    expectTexts(['12 of 12 sessions left']);
    expectNoKeys(['journey_stats', 'journey_week']);
    expect(find.textContaining('first session'), findsOneWidget);
  });

  testWidgets('fits a small phone in Arabic without overflowing', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _Scene.trained([lowPackage], locale: const Locale('ar')).show(tester, const JourneyHeroCard());

    expect(tester.takeException(), isNull);
  });
}

void _renewHeroTests() {
  testWidgets('a low paid package offers to renew with the coach', (tester) async {
    await _Scene.trained([lowPackage]).show(tester, const JourneyHeroCard());

    expectKeys(['journey_renew']);
    expectTexts(['Your package is almost used up', 'Renew with Coach Bassem']);
  });

  testWidgets('with interest requests off, a low package points to the desk', (tester) async {
    final flags = FakeFlags.without(FeatureFlagKeys.ptPackageInterest);
    await _Scene([lowPackage], flags: flags).show(tester, const JourneyHeroCard());

    expectTexts(['Renew your package at the desk.']);
    expect(find.text('Renew with Coach Bassem'), findsNothing);
  });

  testWidgets('a finished paid package keeps the numbers and asks to renew', (tester) async {
    await _Scene.trained([finishedPackage]).show(tester, const JourneyHeroCard());

    expectTexts(['Your package is finished', 'Renew with Coach Bassem']);
    expect(find.textContaining('3 sessions and 4.9 tonnes'), findsOneWidget);
    expectKeys(['journey_stats']);
  });

  testWidgets('a member who had a trial, bought a package and finished it renews: no "trial ended"', (tester) async {
    await _Scene.trained([boughtPackage('paid', at: DateTime(2026, 9, 1)), finishedTrial])
        .show(tester, const JourneyHeroCard());

    expectTexts(['Your package is finished', 'Renew with Coach Bassem']);
    expect(find.text('Your free sessions are done'), findsNothing);
  });

  final afterTrial = {
    'only the trial': ([finishedTrial], findsOneWidget),
    'a package bought since, now used up': ([boughtPackage('paid', at: DateTime(2026, 9, 1)), finishedTrial], findsNothing),
  };
  for (final MapEntry(key: had, value: (packages, planCard)) in afterTrial.entries) {
    testWidgets("the coach's trial plan is offered after the trial, not again after a bought package ($had)", (tester) async {
      await _Scene.trained(packages).show(tester, const TrialConversionCard());

      expect(find.byType(TrialPlanCard), planCard);
    });
  }

  for (final MapEntry(key: had, value: (packages, trialStrip)) in afterTrial.entries) {
    testWidgets('the free-session strip under a recap is for the trial, not for a member who bought ($had)', (tester) async {
      final strip = TrialProgressStrip(summary: trialBoard().summary, strings: const ExerciseProgressStrings(false));
      await _Scene.trained(packages).show(tester, strip);

      expect(find.byKey(const Key('trial_strip')), trialStrip);
    });
  }

  testWidgets('a finished free trial leaves the offer to the trial card', (tester) async {
    await _Scene.trained([finishedTrial]).show(tester, const JourneyHeroCard());

    expectTexts(['Your free sessions are done']);
    expectNoKeys(['journey_renew']);
  });
}

void _freshHeroTests() {
  testWidgets('is welcomed, never shown an empty home', (tester) async {
    await const _Scene([]).show(tester, const JourneyHeroCard());

    expectKeys(['journey_fresh']);
    expectTexts(['Welcome']);
  });
}

void _latestSessionTests() {
  testWidgets('tells the last session: what went up, what the coach said, what is next', (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const LatestSessionCard());

    expectTexts(['Session 3 · Push Day', '1 new record', '«Great energy today»', 'Next session: Add 2.5 kg on bench']);
    expect(find.textContaining('Top set: 62.5 kg × 10'), findsOneWidget);
  });

  testWidgets("a tap opens that session's recap", (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const LatestSessionCard());

    await tester.tap(find.byKey(const Key('latest_session_card')));
    await tester.pumpAndSettle();

    expectTexts(['recap of s3']);
  });

  testWidgets('renders nothing until the coach logs a session', (tester) async {
    await const _Scene([runningPackage]).show(tester, const LatestSessionCard());

    expectNoKeys(['latest_session_card']);
  });
}

void _milestoneTests() {
  testWidgets('shows how far the next round number is', (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const NextMilestoneCard());

    expectTexts(['Next milestone: 5 sessions', '2 sessions to go']);
  });

  testWidgets('a tap opens My training', (tester) async {
    await _Scene.trained([runningPackage]).show(tester, const NextMilestoneCard());

    await tester.tap(find.byKey(const Key('next_milestone_card')));
    await tester.pumpAndSettle();

    expectTexts(['my training page']);
  });

  testWidgets('renders nothing before the first session', (tester) async {
    await const _Scene([runningPackage]).show(tester, const NextMilestoneCard());

    expectNoKeys(['next_milestone_card']);
  });
}

void _notLoadedHeroTests() {
  testWidgets('a failed load never says the package is finished', (tester) async {
    await _Scene.packagesNotLoaded().show(tester, const JourneyHeroCard());

    expectTexts(['Your numbers with your coach']);
    expect(find.text('Your package is finished'), findsNothing);
    expect(find.textContaining("balance isn't showing right now"), findsOneWidget);
    expectNoKeys(['journey_renew']);
  });
}
