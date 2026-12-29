import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_strings.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/nutrition/diet/today_meals_strings.dart';
import 'package:gymapp_trainee/features/plan/presentation/trainee_plan_strings.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_dashboard_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/trial_complete_screen.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/progress_conversion_card.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../exercise_progress_fixtures.dart';
import '../phone/phone_harness.dart';
import '../phone/session_fixtures.dart';
import 'home/journey_fixtures.dart';

PlanDayModel _dayWith(int exercises) => PlanDayModel(
      key: 'a',
      title: 'Day A',
      exercises: [for (var i = 0; i < exercises; i++) PlanExerciseModel(key: 'e$i', name: 'Lift $i')],
    );

PlanWorkoutModel _workoutOf(int sets) => PlanWorkoutModel(
      id: 'w',
      clientId: 'w',
      dayKey: 'a',
      dayTitle: 'Day A',
      completedOn: DateTime(2026, 12, 26),
      setsDone: sets,
    );

/// A session with [improved] lifts that went up since the time before.
class _RecapWith extends Fake implements SessionRecap {
  @override
  final int improved;

  _RecapWith(this.improved);
}

TodayMealsModel _dayOf(int meals) => TodayMealsModel.fromJson({
      'date': '2026-12-26',
      'meals': [for (var i = 0; i < meals; i++) <String, dynamic>{'index': i, 'meal': <String, dynamic>{}}],
    });

SessionPackageTemplateModel _package(int sessions, int days) => SessionPackageTemplateModel(
      id: 'p',
      gymId: 'g1',
      name: 'Gold',
      sessionCount: sessions,
      totalPrice: 1800,
      currency: 'EGP',
      validityDays: days,
    );

Widget _packageCard(int sessions, int days) =>
    Scaffold(body: GymPackageOption(template: _package(sessions, days), selected: false, onTap: () {}));

TrialRecapModel _planFor(int sessions) => TrialRecapModel(
      packageId: 'trial',
      trainerId: 't1',
      trainerName: 'Bassem',
      note: 'Strong start.',
      recommendedSessions: sessions,
      sentAt: DateTime(2026, 11, 13),
      trialFinished: true,
    );

/// Wide enough for the whole trial screen: these tests are about its words, not its layout.
const _wide = Phone('wide', Size(900, 3000));

/// The trial-complete screen of a member who had [sessions] free sessions and then [plan].
PhoneScene _trialScreen(int sessions, {required TrialRecapModel plan, String locale = 'ar'}) {
  final board = trialBoardJson();
  board['sessions'] = (board['sessions'] as List).take(sessions).toList();
  return PhoneScene(const TrialCompleteScreen(), locale: Locale(locale), overrides: [
    authProvider.overrideWith(SignedInMember.new),
    allPackagesProvider.overrideWith((ref) async => [finishedTrial.copyWith(totalSessions: sessions)]),
    activePackagesProvider.overrideWith((ref) async => const <SessionPackageModel>[]),
    gymPackageTemplatesProvider.overrideWith((ref) async => const <SessionPackageTemplateModel>[]),
    myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
    myTrialRecapProvider.overrideWith((ref) async => plan),
    myExerciseProgressProvider.overrideWith((ref) async => ExerciseProgressModel.fromJson(board)),
  ]);
}

/// Weight that went down since November 1st.
final _weightDown = ProgressJourney.from(ProgressJourneyModel(
  userId: 'm1',
  entries: [weighIn('2026-11-01', 95), weighIn('2026-11-02', 91)],
  goal: const ProgressGoalModel(goal: ProgressGoalType.loseFat),
));

/// The progress card that offers to go on after [trial].
PhoneScene _progressCard(SessionPackageModel trial, ProgressJourney journey, {DateTime? now}) =>
    PhoneScene(Scaffold(body: ProgressConversionCard(journey: journey, now: now)), overrides: [
      conversionTrialProvider.overrideWithValue(trial),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
    ]);

/// Arabic nouns change with the count: one, two, 3–10 and 11 and up each read differently.
void main() {
  group('the plan and the streak', _planTests);
  group('home', _homeTests);
  group('packages', _packageTests);
  group('the trial', _trialTests);
}

void _planTests() {
  const ar = TraineePlanStrings(true);

  final exerciseCounts = {1: 'تمرين واحد', 2: 'تمرينين', 5: '5 تمارين', 12: '12 تمرين'};
  for (final MapEntry(key: n, value: says) in exerciseCounts.entries) {
    test('a plan day with $n exercises reads «$says»', () {
      expect(ar.exerciseCount(_dayWith(n)), says);
    });
  }

  final streaks = {1: 'يوم واحد', 2: 'يومين', 7: '7 أيام', 30: '30 يوم'};
  for (final MapEntry(key: n, value: says) in streaks.entries) {
    test('a streak of $n reads «$says», and in English with the right plural', () {
      expect(streakDays(n, isArabic: true), says);
      expect(streakDays(n, isArabic: false), n == 1 ? '1 day' : '$n days');
    });
  }

  final setCounts = {1: 'مجموعة واحدة', 2: 'مجموعتين', 3: '3 مجموعات', 12: '12 مجموعة'};
  for (final MapEntry(key: n, value: says) in setCounts.entries) {
    test('$n sets done in a plan session read «$says»', () => expect(ar.setsDone(_workoutOf(n)), says));
  }
}

void _homeTests() {
  final improvedCounts = {
    1: 'تمرين اتحسن',
    2: 'تمرينين اتحسنوا',
    4: '4 تمارين اتحسنت',
    11: '11 تمرين اتحسن',
  };
  for (final MapEntry(key: n, value: says) in improvedCounts.entries) {
    test('$n lifts that went up read «$says» on home', () => expect(JourneyStrings(true).improved(_RecapWith(n)), says));
  }

  final mealCounts = {1: '0 من وجبة واحدة', 2: '0 من وجبتين', 4: '0 من 4 وجبات', 11: '0 من 11 وجبة'};
  for (final MapEntry(key: n, value: says) in mealCounts.entries) {
    test("a day of $n meals reads «$says»", () => expect(const TodayMealsStrings(true).progress(_dayOf(n)), says));
  }
}

void _packageTests() {
  for (final (sessions, days, says) in const [
    (1, 1, ['حصة واحدة', 'صالحة يوم واحد']),
    (8, 10, ['8 حصص', 'صالحة 10 أيام']),
    (12, 45, ['12 حصة', 'صالحة 45 يوم']),
  ]) {
    testWidgets('a package of $sessions sessions for $days days reads «${says.join('» «')}»', (tester) async {
      await PhoneScene(_packageCard(sessions, days)).show(tester, Phone.iphone);

      for (final words in says) {
        expect(find.textContaining(words), findsOneWidget, reason: words);
      }
    });
  }

  testWidgets('a package valid for one day says "1 day" in English', (tester) async {
    await PhoneScene(_packageCard(8, 1), locale: const Locale('en')).show(tester, Phone.iphone);

    expect(find.textContaining('valid 1 day'), findsOneWidget);
    expect(find.textContaining('1 days'), findsNothing);
  });

  final recommended = {1: 'الباقة المقترحة: حصة واحدة', 8: 'الباقة المقترحة: 8 حصص', 12: 'الباقة المقترحة: 12 حصة'};
  for (final MapEntry(key: n, value: says) in recommended.entries) {
    testWidgets("the coach's plan for $n sessions reads «$says»", (tester) async {
      final card = Scaffold(body: SingleChildScrollView(child: TrialPlanCard(recap: _planFor(n))));
      await PhoneScene(card, overrides: [myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none)])
          .show(tester, Phone.iphone);

      expect(find.text(says), findsOneWidget);
    });
  }
}

void _trialTests() {
  final freeLeft = {1: 'متبقي حصة واحدة مجانية', 2: 'متبقي حصتين مجانيتين', 3: 'متبقي 3 حصص مجانية'};
  for (final MapEntry(key: n, value: says) in freeLeft.entries) {
    testWidgets('$n free sessions left read «$says» on the progress card', (tester) async {
      final trial = runningPackage.copyWith(isTrial: true, totalSessions: 3, remainingSessions: n);
      final nothingMeasured = ProgressJourney.from(const ProgressJourneyModel(userId: 'm1', entries: []));
      await _progressCard(trial, nothingMeasured).show(tester, Phone.iphone);

      expect(find.text(says), findsOneWidget);
    });
  }

  final since = {2: 'خلال يومين', 10: 'خلال 10 أيام', 24: 'خلال 24 يوم'};
  for (final MapEntry(key: n, value: says) in since.entries) {
    testWidgets('a result reached in $n days reads «$says» on the progress card', (tester) async {
      await _progressCard(finishedTrial, _weightDown, now: DateTime(2026, 11, 1 + n)).show(tester, Phone.iphone);

      expect(find.text(says), findsOneWidget);
    });
  }

  final suggested = {1: 'المقترح: حصة واحدة', 8: 'المقترح: 8 حصص', 12: 'المقترح: 12 حصة'};
  for (final MapEntry(key: n, value: says) in suggested.entries) {
    testWidgets('$n suggested sessions read «$says» once the trial is over', (tester) async {
      await _trialScreen(3, plan: _planFor(n)).show(tester, _wide);

      expect(find.text(says), findsOneWidget);
    });
  }

  for (final (sessions, locale, label) in const [(1, 'ar', 'حصة'), (3, 'ar', 'حصص'), (1, 'en', 'session'), (3, 'en', 'sessions')]) {
    testWidgets('a trial of $sessions counts its «$label» ($locale)', (tester) async {
      await _trialScreen(sessions, plan: _planFor(12), locale: locale).show(tester, _wide);

      expect(find.descendant(of: find.byKey(const Key('trial_summary')), matching: find.text(label)), findsOneWidget);
    });
  }
}
