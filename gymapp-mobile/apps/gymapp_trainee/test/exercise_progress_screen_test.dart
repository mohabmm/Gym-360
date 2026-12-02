import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/milestone_memory.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/exercise_progress_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/session_progress_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import 'exercise_progress_fixtures.dart';

class _PtFlags implements FeatureFlagService {
  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async => current;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

ProgressJourney _journeyWithGoal(ProgressGoalType goal) => ProgressJourney.from(
      ProgressJourneyModel(userId: 'm1', entries: const [], goal: ProgressGoalModel(goal: goal)),
    );

/// What the member has: their goal, app language, and a used-up trial (if any).
typedef _Member = ({ProgressGoalType goal, String locale, SessionPackageModel? finishedTrial});

const _Member _defaultMember = (goal: ProgressGoalType.buildMuscle, locale: 'en', finishedTrial: null);

class _Memory implements MilestoneMemory {
  MilestoneTotals? seen;
  _Memory([this.seen]);
  @override
  MilestoneTotals? read() => seen;
  @override
  Future<void> write(MilestoneTotals totals) async => seen = totals;
}

SessionPackageModel _paid(int left) =>
    SessionPackageModel(id: 'pk1', status: 'Active', trainerName: 'Ali', totalSessions: 12, remainingSessions: left);

/// Everything around the board: the member, their packages and bookings, milestone memory, screen.
class _Setup {
  final _Member member;
  final List<SessionPackageModel> packages;
  final List<SessionModel> upcoming;
  final MilestoneMemory? memory;
  final Widget home;

  const _Setup({
    this.member = _defaultMember,
    this.packages = const [],
    this.upcoming = const [],
    this.memory,
    this.home = const ExerciseProgressScreen(),
  });
}

Future<void> _pump(WidgetTester tester, ExerciseProgressModel board, {_Setup setup = const _Setup()}) async {
  final _Setup(:member, :packages, :upcoming, :memory, :home) = setup;
  final (:goal, :locale, :finishedTrial) = member;
  await tester.pumpWidget(const SizedBox()); // fresh ProviderScope, so new overrides apply
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_PtFlags()),
      myExerciseProgressProvider.overrideWith((ref) async => board),
      progressJourneyProvider.overrideWith((ref) async => _journeyWithGoal(goal)),
      finishedTrialProvider.overrideWithValue(finishedTrial),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
      myTrialRecapProvider.overrideWith((ref) async => null),
      activePackagesProvider.overrideWith((ref) async => packages),
      upcomingSessionsProvider.overrideWith((ref) async => upcoming),
      milestoneMemoryProvider.overrideWithValue(memory),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  _boardTests();
  _nextStepTests();
}

void _boardTests() {
  testWidgets('trial member sees the coach numbers framed by their goal and the keep-training line', (tester) async {
    await _pump(tester, trialBoard());

    expect(find.text('My training'), findsOneWidget);
    expect(find.text('Goal: build muscle — we follow your working weight'), findsOneWidget);
    expect(find.text('Stronger on 1 of 1 exercises'), findsOneWidget);
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Coached sessions'), findsOneWidget);
    expect(find.textContaining('Session 3 · Trial'), findsOneWidget);
    expect(find.text('Muscle balance'), findsOneWidget);
    expect(find.textContaining('Keep training with your coach'), findsOneWidget);
    expect(find.textContaining('sessions left in your package'), findsNothing);
  });

  testWidgets('lose-fat goal leads with total work', (tester) async {
    await _pump(tester, trialBoard(), setup: _Setup(member: (goal: ProgressGoalType.loseFat, locale: 'en', finishedTrial: null)));
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();

    expect(find.textContaining('More work on 1 of 1 exercises'), findsOneWidget);
    expect(find.textContaining('Total work:'), findsOneWidget);
  });

  testWidgets('paid member: no trial footer', (tester) async {
    await _pump(tester, trialBoard(paid: true));

    expect(find.textContaining('Keep training with your coach'), findsNothing);
  });

  testWidgets('Arabic screen renders right-to-left', (tester) async {
    await _pump(tester, trialBoard(), setup: _Setup(member: (goal: ProgressGoalType.buildMuscle, locale: 'ar', finishedTrial: null)));

    expect(find.text('تمريني'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('نوفمبر 2026'))), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trial used up: the keep-training card leads the screen', (tester) async {
    const trial = SessionPackageModel(
        id: 'p1', status: 'Exhausted', isTrial: true, trainerName: 'Coach Ali', totalSessions: 3, remainingSessions: 0);
    await _pump(tester, trialBoard(), setup: _Setup(member: (goal: ProgressGoalType.buildMuscle, locale: 'en', finishedTrial: trial)));

    final card = find.text('Your free sessions are done 🎉');
    expect(card, findsOneWidget);
    expect(find.textContaining('carry on with a package'), findsOneWidget);
    expect(tester.getTopLeft(card).dy, lessThan(tester.getTopLeft(find.text('Sessions')).dy));
  });
}

/// Renew, first-session info, session screen and milestones.
void _nextStepTests() {
  testWidgets('paid package nearly used: renew card with the interest button; 3 left hides it', (tester) async {
    await _pump(tester, trialBoard(paid: true), setup: _Setup(packages: [_paid(2)]));
    expect(find.text('2 sessions left in your package'), findsOneWidget);
    expect(find.text('I want to renew'), findsOneWidget);

    await _pump(tester, trialBoard(paid: true), setup: _Setup(packages: [_paid(3)]));
    expect(find.textContaining('left in your package'), findsNothing);
  });

  testWidgets('nothing logged yet: informative first-session story, no buttons', (tester) async {
    final next = SessionModel(
      id: 'x', gymId: 'g', trainerId: 't', memberId: 'm', sessionType: 'PT', status: 'Scheduled',
      scheduledAt: DateTime.now().add(const Duration(days: 2)), durationMinutes: 60, createdAt: DateTime.now(),
    );
    await _pump(tester, ExerciseProgressModel.fromJson(const {}), setup: _Setup(packages: [_paid(10)], upcoming: [next]));

    expect(find.text('Your progress story starts at your first session with Coach Ali'), findsOneWidget);
    expect(find.textContaining('Your next session:'), findsOneWidget);
    expect(find.text('Your coach logs every session'), findsOneWidget);
    expect(find.text('Your new personal records'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('a card opens the session screen: record, set table, coach recap', (tester) async {
    await _pump(tester, trialBoard(), setup: const _Setup(home: SessionProgressScreen(sessionId: 's3')));

    expect(find.text('Session details'), findsOneWidget);
    expect(find.text('NEW PERSONAL RECORD'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Great energy today'), findsOneWidget);
    expect(find.text('Add 2.5 kg on bench'), findsOneWidget);
  });

  testWidgets('a milestone is celebrated once; the first look only records', (tester) async {
    final memory = _Memory((sessions: 0, tonnes: 0));
    await _pump(tester, trialBoard(), setup: _Setup(memory: memory));
    // 0 → 3 sessions crosses "1 session"; 0 → 4.9 t crosses "1 tonne", and tonnes win.
    expect(find.text('1 tonne lifted!'), findsOneWidget);
    expect(memory.seen?.sessions, 3);

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();
    await _pump(tester, trialBoard(), setup: _Setup(memory: memory));
    expect(find.text('Keep going'), findsNothing);

    final fresh = _Memory();
    await _pump(tester, trialBoard(), setup: _Setup(memory: fresh));
    expect(find.text('Keep going'), findsNothing);
    expect(fresh.seen?.sessions, 3);
  });
}
