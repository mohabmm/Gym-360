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
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_dashboard_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/session_progress_screen.dart';
import 'package:gymapp_trainee/features/scheduling/data/repositories/scheduling_repository.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import 'exercise_progress_fixtures.dart';
import 'phone/session_fixtures.dart';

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

ProgressJourney _journeyWithGoal(ProgressGoalType goal, List<BodyMetricEntryModel> weighIns) => ProgressJourney.from(
      ProgressJourneyModel(userId: 'm1', entries: weighIns, goal: ProgressGoalModel(goal: goal)),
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
  final SchedulingRepository? repo;

  /// The coach's weigh-ins, oldest first.
  final List<BodyMetricEntryModel> weighIns;

  const _Setup({
    this.member = _defaultMember,
    this.packages = const [],
    this.upcoming = const [],
    this.memory,
    this.home = const ExerciseProgressScreen(),
    this.repo,
    this.weighIns = const [],
  });
}

/// Records the member feedback the recap's "How did it feel?" row sends.
class _FeedbackRepo implements SchedulingRepository {
  final sent = <(String, Map<String, dynamic>)>[];

  @override
  Future<void> logMemberFeedback(String sessionId, Map<String, dynamic> body) async => sent.add((sessionId, body));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, ExerciseProgressModel board, {_Setup setup = const _Setup()}) async {
  final _Setup(:member, :packages, :upcoming, :memory, :home, :repo, :weighIns) = setup;
  final (:goal, :locale, :finishedTrial) = member;
  await tester.pumpWidget(const SizedBox()); // fresh ProviderScope, so new overrides apply
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_PtFlags()),
      myExerciseProgressProvider.overrideWith((ref) async => board),
      progressJourneyProvider.overrideWith((ref) async => _journeyWithGoal(goal, weighIns)),
      finishedTrialProvider.overrideWithValue(finishedTrial),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
      myTrialRecapProvider.overrideWith((ref) async => null),
      activePackagesProvider.overrideWith((ref) async => packages),
      upcomingSessionsProvider.overrideWith((ref) async => upcoming),
      milestoneMemoryProvider.overrideWithValue(memory),
      sessionDetailProvider.overrideWith((ref, id) async => throw StateError('not loaded in tests')),
      if (repo != null) schedulingRepositoryProvider.overrideWithValue(repo),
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
  _recapTests();
  _overviewTests();
  _recapActionTests();
}

/// Every finder matches exactly one widget.
void _expectAllOnce(List<Finder> finders) {
  for (final f in finders) {
    expect(f, findsOneWidget);
  }
}

void _boardTests() {
  testWidgets('trial member sees the coach numbers framed by their goal and the keep-training line', (tester) async {
    await _pump(tester, trialBoard());

    expect(find.text('My training'), findsOneWidget);
    expect(find.text('Goal: build muscle — we follow your working weight'), findsOneWidget);
    expect(find.text('Stronger on 1 of 1 exercises'), findsOneWidget);
    expect(find.text('Sessions'), findsOneWidget);
    expect(find.text('Sessions with exercises'), findsOneWidget);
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

}

void _recapTests() {
  testWidgets('a card opens the session screen: record, coach recap, folded sets, feel row, trial strip', (tester) async {
    await _pump(tester, trialBoard(), setup: const _Setup(home: SessionProgressScreen(sessionId: 's3')));

    _expectAllOnce([
      find.text('Session details'),
      find.text('NEW PERSONAL RECORD'),
      find.text('“Great energy today”'),
      find.text('Add 2.5 kg on bench'),
      find.text('How did it feel?'),
      find.byKey(const Key('trial_strip')),
      find.text('Free session 3 of 20'),
      find.byKey(const Key('recap_share_record')),
      find.byKey(const Key('recap_share_appbar')),
    ]);
    expect(find.text('TODAY'), findsNothing); // sets folded
    for (final k in ['recap_today_you_lifted', 'recap_what_you_did', 'recap_see_my_progress']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
  });

}

void _overviewTests() {
  for (final (locale, firstDay) in [('ar', 'سبت'), ('en', 'M')]) {
    testWidgets('the week on the Overview starts where Home starts it: "$firstDay" first in $locale', (tester) async {
      const member = (goal: ProgressGoalType.buildMuscle, finishedTrial: null);
      await _pump(tester, trialBoard(),
          setup: _Setup(member: (goal: member.goal, locale: locale, finishedTrial: member.finishedTrial), home: const ProgressDashboardScreen()));

      expect(tester.widget<Text>(find.byKey(const Key('overview_week_day_0'))).data, firstDay);
    });
  }

  testWidgets("today's session is ticked under today's name in the Arabic week, which starts on Saturday", (tester) async {
    final today = DateTime.now();
    final json = trialBoardJson();
    (json['sessions'] as List).last['date'] = today.toIso8601String().substring(0, 10);
    await _pump(tester, ExerciseProgressModel.fromJson(json),
        setup: const _Setup(
          member: (goal: ProgressGoalType.buildMuscle, locale: 'ar', finishedTrial: null),
          home: ProgressDashboardScreen(),
        ));

    final name = find.byKey(Key('overview_week_day_${(today.weekday - DateTime.saturday + 7) % 7}'));
    expect(tester.widget<Text>(name).data, ArabicDays.short[today.weekday % 7]);
    final day = find.ancestor(of: name, matching: find.byType(Column)).first;
    expect(find.descendant(of: day, matching: find.byIcon(Icons.check)), findsOneWidget);
  });

  testWidgets('a body change keeps its sign in front of the number on an Arabic screen', (tester) async {
    await _pump(tester, trialBoard(),
        setup: _Setup(
          member: (goal: ProgressGoalType.loseFat, locale: 'ar', finishedTrial: null),
          home: const ProgressDashboardScreen(),
          weighIns: [weighIn('2026-11-01', 90), weighIn('2026-11-20', 88)],
        ));

    final change = tester.widget<Text>(find.byKey(const Key('overview_change_weight')));
    expect(change.data, startsWith('−'));
    expect(change.textDirection, TextDirection.ltr);
  });

  testWidgets('Progress tab: Overview leads with the win and totals; Strength holds the coach board', (tester) async {
    await _pump(tester, trialBoard(), setup: const _Setup(home: ProgressDashboardScreen()));

    _expectAllOnce([
      for (final k in ['progress_tab_overview', 'overview_hero', 'overview_milestones', 'overview_week']) find.byKey(Key(k)),
      find.textContaining("You're already stronger: Bench press +2.5 kg"),
    ]);
    expect(tester.widget<Text>(find.byKey(const Key('overview_sessions'))).data, '3');
    expect(find.byKey(const Key('overview_projection')), findsNothing); // < 3 bench sessions

    await tester.tap(find.byKey(const Key('progress_tab_strength')));
    await tester.pumpAndSettle();
    expect(find.text('Sessions with exercises'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Overview shows "where you\'re heading" once a lift has 3 rising sessions', (tester) async {
    final json = trialBoardJson();
    final bench = (json['exercises'] as List).first as Map;
    final entries = bench['entries'] as List;
    entries.add(<String, dynamic>{...(entries.last as Map<String, dynamic>), 'sessionId': 's9', 'date': '2026-11-15', 'sessionNumber': 9, 'weight': 65});
    await _pump(tester, ExerciseProgressModel.fromJson(json), setup: const _Setup(home: ProgressDashboardScreen()));

    expect(find.byKey(const Key('overview_projection')), findsOneWidget);
    expect(find.text("Where you're heading"), findsOneWidget);
  });

}

void _recapActionTests() {
  testWidgets('one tap on "Tough" sends RPE 7 with default rating/satisfaction, then thanks', (tester) async {
    final repo = _FeedbackRepo();
    await _pump(tester, trialBoard(), setup: _Setup(home: const SessionProgressScreen(sessionId: 's3'), repo: repo));

    await tester.tap(find.byKey(const Key('feel_7')));
    await tester.pumpAndSettle();

    expect(repo.sent.single.$1, 's3');
    expect(repo.sent.single.$2, {'rating': 5, 'satisfaction': 5, 'perceivedExertion': 7});
    expect(find.byKey(const Key('feel_thanks')), findsOneWidget);
  });

  testWidgets('a paid member gets book/renew, not the trial strip', (tester) async {
    await _pump(tester, trialBoard(paid: true),
        setup: _Setup(home: const SessionProgressScreen(sessionId: 's3'), packages: [_paid(2)]));

    expect(find.byKey(const Key('trial_strip')), findsNothing);
    expect(find.textContaining('sessions left in your package'), findsOneWidget);
  });

  testWidgets('trial used up: the strip leads to the packages', (tester) async {
    final json = trialBoardJson();
    (json['summary'] as Map)['trialSessionsTotal'] = 3;
    await _pump(tester, ExerciseProgressModel.fromJson(json),
        setup: const _Setup(home: SessionProgressScreen(sessionId: 's3')));

    expect(find.text('Free sessions done 🎉'), findsOneWidget);
    expect(find.text('Keep going with your coach'), findsOneWidget);
    expect(find.byKey(const Key('trial_book_next')), findsNothing);
  });

  testWidgets('share opens the story card with the gym name', (tester) async {
    await _pump(tester, trialBoard(), setup: const _Setup(home: SessionProgressScreen(sessionId: 's3')));

    await tester.tap(find.byKey(const Key('recap_share_appbar')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('share_gym_name')), findsOneWidget);
    expect(find.byKey(const Key('share_trained_at')), findsOneWidget);
    expect(find.text('Lifted today'), findsOneWidget);
    expect(find.byKey(const Key('share_card_send')), findsOneWidget);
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
