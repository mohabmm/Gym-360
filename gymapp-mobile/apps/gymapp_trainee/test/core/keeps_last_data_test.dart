import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/last_data.dart';
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/screens/notifications_screen.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/home/presentation/screens/home_screen.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_cards.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/next_session_card.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/weekly_activity_chart.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/screens/membership_screen.dart';
import 'package:gymapp_trainee/features/nutrition/diet/diet_providers.dart';
import 'package:gymapp_trainee/features/nutrition/diet/today_meals_card.dart';
import 'package:gymapp_trainee/features/plan/data/challenge_providers.dart';
import 'package:gymapp_trainee/features/plan/data/my_plan_view.dart';
import 'package:gymapp_trainee/features/plan/data/plan_providers.dart';
import 'package:gymapp_trainee/features/plan/presentation/challenge_card.dart';
import 'package:gymapp_trainee/features/plan/presentation/my_plan_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_day_screen.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_today_card.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/exercise_progress_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_dashboard_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/session_progress_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/progress_overview.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/pt_sessions_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/session_detail_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/upcoming_sessions_screen.dart';

import '../exercise_progress_fixtures.dart';
import '../features/home/journey_fixtures.dart';
import '../features/plan/plan_fixtures.dart';
import '../phone/member_fixtures.dart';
import '../phone/phone_harness.dart';
import '../phone/session_fixtures.dart';

const _challenge = ChallengeStatusModel(
  status: ChallengeStatusModel.active,
  count: 8,
  target: 12,
  daysLeft: 9,
  rewardTextAr: 'جلسة متابعة',
  rewardTextEn: 'A follow-up',
);

const _meals = TodayMealsModel(
  planId: 'diet-1',
  planName: 'Cut',
  targetCalories: 1800,
  meals: [TodayMealModel(index: 0, meal: DietMealModel(mealType: 'Lunch', name: 'Koshary', calories: 600))],
);

final _water = WaterLogModel(id: 'w', userId: 'm1', date: DateTime(2026, 12, 26), totalMl: 1500, targetMl: 2500, entries: const []);

final _weighIns = ProgressJourneyModel(
  userId: 'm1',
  entries: [weighIn('2026-11-01', 95), weighIn('2026-12-01', 91)],
  goal: const ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: 85),
);

final _notification = NotificationModel(
  id: 'n1',
  userId: 'm1',
  title: 'Recap ready',
  body: 'Session 3',
  type: 'session_recap',
  createdAt: DateTime(2026, 12, 26),
);

final _bookedSession = SessionDetailModel(
  id: 'next',
  gymId: 'g1',
  trainerId: 't1',
  memberId: 'm1',
  scheduledAt: DateTime(2027, 1, 3, 18),
  durationMinutes: 60,
  sessionType: 'PersonalTraining',
  focus: 'Back day',
  status: 'Scheduled',
  createdAt: DateTime(2026, 12, 20),
);

/// The server as the member's phone reaches it: it answers while there is signal and every
/// request fails once the signal is gone.
class _Server {
  bool signal = true;

  /// Every package the member had.
  final List<SessionPackageModel> packages;

  _Server([List<SessionPackageModel>? packages]) : packages = packages ?? [runningPackage, finishedPackage, finishedTrial];

  Future<T> _answer<T>(T value) async => signal ? value : throw const SocketException('no signal');

  late final List<Override> overrides = [
    authProvider.overrideWith(SignedInMember.new),
    ...ptMember(runningPackage),
    mySessionsAllProvider.overrideWith((ref) => _answer(fiveLoggedSessions())),
    activePackagesProvider.overrideWith((ref) => _answer([runningPackage])),
    allPackagesProvider.overrideWith((ref) => _answer(packages)),
    myExerciseProgressProvider.overrideWith((ref) => _answer(trialBoard(paid: true))),
    myPlanProvider.overrideWith((ref) => _answer(MyPlanView.build(myPlan()))),
    myChallengeProvider.overrideWith((ref) => _answer(_challenge)),
    todayMealsProvider.overrideWith((ref) => _answer(_meals)),
    upcomingSessionsListProvider.overrideWith((ref) => _answer([bookedSession('next', DateTime(2030, 1, 5, 18))])),
    upcomingSessionsProvider.overrideWith((ref) => ref.watch(upcomingSessionsListProvider.future)),
    progressDashboardProvider.overrideWith((ref) => _answer(const ProgressDashboardModel(currentWorkoutStreak: 77))),
    progressJourneyProvider.overrideWith((ref) => _answer(ProgressJourney.from(_weighIns))),
    todaysWaterProvider.overrideWith((ref) => _answer(_water)),
    myPlanProgressProvider.overrideWith((ref) => _answer(const PlanProgressModel(stats: PlanWeekStatsModel(thisWeek: 5, weekTarget: 12)))),
    featureFlagServiceProvider.overrideWithValue(FakeFlags(_everySection)),
    gymBrandingProvider.overrideWith((ref) async => null),
    unreadNotificationCountProvider.overrideWith((ref) async => 0),
    announcementsProvider.overrideWith((ref) async => const <AnnouncementModel>[]),
    notificationsProvider.overrideWith((ref) => _answer([_notification])),
    sessionDetailProvider.overrideWith((ref, id) => _answer(_bookedSession)),
  ];
}

/// A screen fed by the reload and what it shows once its data has loaded.
class _Screen {
  final String name;
  final Widget screen;
  final String shownKey;

  const _Screen(this.name, this.screen, {required this.shownKey});

  Finder get shown => find.byKey(Key(shownKey));
}

const _mySessions = _Screen('My sessions', PtSessionsScreen(), shownKey: 'session_card_s1');
const _myPackages = _Screen('My packages', MembershipScreen(), shownKey: 'running_package_p1');

/// The "could not load, retry" block a screen shows in place of its data.
final _loadError = find.byType(AppErrorWidget);

/// Shows [screen] with its data loaded and brought into view.
Future<ProviderContainer> _open(WidgetTester tester, _Screen screen, _Server server) async {
  await PhoneScene(screen.screen, overrides: server.overrides).show(tester, Phone.iphone);
  await tester.scrollUntilVisible(screen.shown, 200, scrollable: find.byType(Scrollable).first);
  return ProviderScope.containerOf(tester.element(find.byType(screen.screen.runtimeType)));
}

/// A card of the home screen on a page of its own.
Widget _onHome(Widget card) => Scaffold(body: SingleChildScrollView(child: card));

/// A screen or card the reload feeds, with words that are on it once loaded; [tab] is the tab to
/// open first.
typedef _Fed = ({Widget screen, String words, String? tab});

_Fed _fed(Widget screen, String words, {String? tab}) => (screen: screen, words: words, tab: tab);

final _others = <String, _Fed>{
  'My plan': _fed(const MyPlanScreen(), 'اليوم أ'),
  'the progress of the plan': _fed(const MyPlanScreen(), '5/12', tab: 'تقدمي'),
  'a plan day': _fed(const PlanDayScreen(dayKey: 'w1a'), 'سكوات'),
  'My training': _fed(const ExerciseProgressScreen(), 'ضغط صدر'),
  'a session recap': _fed(const SessionProgressScreen(sessionId: 's3'), 'Great energy today'),
  'the progress overview': _fed(const Scaffold(body: ProgressOverview()), 'ضغط صدر'),
  'the body page': _fed(const ProgressDashboardScreen(), '91', tab: 'الجسم'),
  'the schedule': _fed(const UpcomingSessionsScreen(), 'الجلسات القادمة'),
  'the notifications': _fed(const NotificationsScreen(), 'Recap ready'),
  'a booked session': _fed(const SessionDetailScreen(sessionId: 'next'), 'Back day'),
  'the balance on home': _fed(_onHome(const JourneyHeroCard()), 'باقي'),
  'the next session on home': _fed(_onHome(const NextSessionCard()), 'مع المدرب'),
  'the plan on home': _fed(_onHome(const PlanTodayCard()), 'سكوات'),
  'the challenge on home': _fed(_onHome(const ChallengeCard()), '8 / 12'),
  "today's meals on home": _fed(_onHome(const TodayMealsCard()), 'Koshary'),
  'the week chart on home': _fed(_onHome(WeeklyActivityChart(now: DateTime(2026, 11, 4))), 'خ'),
  'the streak on home': _fed(const HomeScreen(), '77'),
  'the water on home': _fed(const HomeScreen(), '1.5 لتر'),
  'the change since day one on home': _fed(const HomeScreen(), '91'),
};

/// The gym with every home section switched on.
final _everySection = FeatureFlags(
  values: {
    for (final key in [
      ...FeatureFlagKeys.ptModuleDefaults,
      FeatureFlagKeys.gamificationStreaks,
      FeatureFlagKeys.nutrition,
      FeatureFlagKeys.ptProgressMeasurements,
    ])
      key: true,
  },
  preset: 'custom',
  origin: FeatureFlagsOrigin.server,
);

/// Shows [fed] with its data loaded, then reloads everything with no signal.
Future<Finder> _reloadWithoutSignal(WidgetTester tester, _Fed fed, [_Server? used]) async {
  final server = used ?? _Server();
  await PhoneScene(fed.screen, overrides: server.overrides).show(tester, const Phone('everything in view', Size(900, 4000)));
  if (fed.tab case final tab?) {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }
  final shown = find.textContaining(fed.words, skipOffstage: false);
  expect(shown, findsWidgets, reason: 'loaded');

  server.signal = false;
  ProviderScope.containerOf(tester.element(find.byType(fed.screen.runtimeType))).read(memberDataRefresherProvider).refresh();
  await tester.pumpAndSettle();
  return shown;
}

void _otherScreenTests() {
  for (final MapEntry(key: name, value: fed) in _others.entries) {
    testWidgets('$name keeps what it showed when a reload finds no signal', (tester) async {
      final shown = await _reloadWithoutSignal(tester, fed);

      expect(shown, findsWidgets, reason: 'the last data is still there, so it stays on screen');
      expect(_loadError, findsNothing);
    });
  }

  testWidgets('a finished package is still finished, with its renew step, when a reload finds no signal', (tester) async {
    final hero = _fed(_onHome(const JourneyHeroCard()), 'باقتك خلصت');

    expect(await _reloadWithoutSignal(tester, hero, _Server([finishedPackage])), findsOneWidget);
  });
}

void main() {
  _otherScreenTests();
  _pulledTests();
  _nextSessionTests();

  for (final screen in const [_mySessions, _myPackages]) {
    testWidgets('${screen.name} keeps what it showed when coming back to the app finds no signal', (tester) async {
      final server = _Server();
      final container = await _open(tester, screen, server);

      server.signal = false;
      container.read(memberDataRefresherProvider).refresh();
      await tester.pumpAndSettle();

      expect(screen.shown, findsOneWidget, reason: 'the last data is still there, so it stays on screen');
      expect(_loadError, findsNothing);
    });

    testWidgets('${screen.name} shows the error once another member has used the app', (tester) async {
      final server = _Server();
      final container = await _open(tester, screen, server);

      // What is in memory may be the previous member's from here on.
      container.read(keepLastDataProvider.notifier).state = false;
      server.signal = false;
      container.read(memberDataRefresherProvider).refresh();
      await tester.pumpAndSettle();

      // "My sessions" says it twice: the packages and the sessions each have their own retry.
      expect(_loadError, findsNWidgets(screen == _mySessions ? 2 : 1));
      expect(screen.shown, findsNothing);
    });
  }
}

void _pulledTests() {
  final pulled = {
    'My sessions': const PtSessionsScreen(),
    'My packages': const MembershipScreen(),
    'My plan': const MyPlanScreen(),
    'My training': const ExerciseProgressScreen(),
  };
  for (final MapEntry(key: name, value: screen) in pulled.entries) {
    testWidgets('pulling down on $name with no signal keeps it and says it could not refresh', (tester) async {
      final server = _Server();
      await PhoneScene(screen, overrides: server.overrides).show(tester, Phone.iphone);
      final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

      server.signal = false;
      await tester.drag(list, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(find.text('معرفناش نحدّث دلوقتي. دي آخر بيانات اتحمّلت.'), findsOneWidget);
      expect(_loadError, findsNothing);
    });
  }
}

void _nextSessionTests() {
  // This card follows the Schedule tab's list, so each reload blinked it to a grey skeleton.
  testWidgets('the next session on home stays on screen while its list is loaded again', (tester) async {
    final slow = Completer<List<SessionModel>>();
    final lists = [Future.value([bookedSession('next', DateTime(2030, 1, 5, 18))]), slow.future];
    var loads = 0;
    await PhoneScene(_onHome(const NextSessionCard()), overrides: [
      authProvider.overrideWith(SignedInMember.new),
      upcomingSessionsListProvider.overrideWith((ref) => lists[loads++]),
    ]).show(tester, Phone.iphone);
    expect(find.textContaining('مع المدرب'), findsOneWidget);

    ProviderScope.containerOf(tester.element(find.byType(NextSessionCard))).invalidate(upcomingSessionsListProvider);
    await tester.pump();
    await tester.pump();

    expect(loads, 2);
    expect(find.textContaining('مع المدرب'), findsOneWidget);
    slow.complete(const []);
    await tester.pumpAndSettle();
  });
}
