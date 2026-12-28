import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';

import '../exercise_progress_fixtures.dart';
import 'languages.dart';
import 'member_app.dart';

/// Every address of the app and the title of the screen it opens, in Arabic. The food screens
/// have their own tests.
const _screens = {
  AppRoutes.home: 'Mona',
  PlanRoutes.plan: 'خطتي',
  '/plan/day/w1a': 'اليوم أ',
  AppRoutes.workouts: 'مكتبة التمارين',
  AppRoutes.exerciseLibrary: 'مكتبة التمارين',
  AppRoutes.workoutHistory: 'سجل التمارين',
  '${AppRoutes.workoutPreview}?workoutId=workout-1': 'تمرين من المدرب',
  AppRoutes.progress: 'تقدمي',
  AppRoutes.logMeasurements: 'قياسات الجسم',
  AppRoutes.inBodyScan: 'قراءة InBody',
  AppRoutes.trialComplete: 'جدّد باقتك',
  AppRoutes.schedule: 'الجدول',
  AppRoutes.bookSession: 'احجز جلسة',
  '/schedule/feedback/s3': 'تقييم الحصة',
  '/schedule/sessions/s3': 'تفاصيل الحصة',
  AppRoutes.classSchedule: 'الحصص الجماعية',
  AppRoutes.more: 'المزيد',
  AppRoutes.chat: 'المحادثات',
  AppRoutes.notifications: 'الإشعارات',
  AppRoutes.announcements: 'الإعلانات',
  AppRoutes.leaderboard: 'المتصدرون',
  '/more/trainer/trainer-1': 'ملف المدرب',
  '/more/rate-trainer/s3': 'تقييم المدرب',
  AppRoutes.settings: 'الإعدادات',
  AppRoutes.checkin: 'تسجيل الحضور',
  AppRoutes.membership: 'عضويتي',
  AppRoutes.exerciseProgress: 'تمريني',
  '/more/exercise-progress/session/s3': 'تفاصيل الحصة',
};

void main() {
  MemberApp.setUpPhone();

  group('every screen opens from its address, in Arabic, with nothing left in English', () {
    memberTest('for a member in the middle of a package', (tester, app) async {
      await app.open(tester);
      await _visitAll(tester, app, titles: true);
    });

    memberTest('for a member of a PT gym who finished the free trial', (tester, app) async {
      _trialDone(app.server);
      await app.open(tester);
      await _visitAll(tester, app);
    });

    memberTest('for a member whose gym has nothing for them yet', (tester, app) async {
      _nothingYet(app.server);
      await app.open(tester);
      await _visitAll(tester, app);
    });

    memberTest('and when the server fails, each says so in Arabic instead of loading for ever', (tester, app) async {
      app.server.breakDown();
      await app.open(tester);
      await _visitAll(tester, app);
    });
  });

  group('a member whose coach has no name anywhere reads "your coach"', _namelessTests);

  group('a member who picked English never meets Arabic', () {
    memberTest('in the middle of a package', (tester, app) async {
      await app.open(tester, language: 'en');
      await _visitAll(tester, app);
    });

    memberTest('after the free trial, in a PT gym', (tester, app) async {
      _trialDone(app.server);
      await app.open(tester, language: 'en');
      await _visitAll(tester, app);
    });

    memberTest('with nothing there yet', (tester, app) async {
      _nothingYet(app.server);
      await app.open(tester, language: 'en');
      await _visitAll(tester, app);
    });

    memberTest('when the server fails', (tester, app) async {
      app.server.breakDown();
      await app.open(tester, language: 'en');
      await _visitAll(tester, app);
    });
  });
}

void _namelessTests() {
  for (final language in ['ar', 'en']) {
    memberTest('and never "Coach null" ($language)', (tester, app) async {
      _nobodyNamed(app.server);
      await app.open(tester, language: language);
      await _visitAll(tester, app);
    });
  }
}

/// The desk wrote no coach on the packages or on the membership.
void _nobodyNamed(GymServer server) => server.answers
  ..[ApiEndpoints.profile] = {
    ...member(),
    'gymMemberships': [
      {'gymId': 'gym-1', 'gymName': 'Test Gym', 'isActive': true},
    ],
  }
  ..[ApiEndpoints.myPackages] = {
    'items': [
      for (final package in [
        {...runningPackageJson(), 'remainingSessions': 2},
        ...finishedPackagesJson(),
      ])
        {...package, 'trainerName': null, 'trainerId': '00000000-0000-0000-0000-000000000000'},
    ],
  };

/// A PT gym: no booking, the coach logs. The member's free sessions are used up, the coach sent
/// a plan, and one session waits for the member's word.
void _trialDone(GymServer server) => server.answers
  ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
  ..[ApiEndpoints.myPackages] = {
    'items': [trialPackageJson()],
  }
  ..[ApiEndpoints.myExerciseProgress] = trialBoardJson()
  ..[ApiEndpoints.myTrialRecap] = {
    'id': 'recap-1',
    'packageId': 'trial-1',
    'trainerId': 'trainer-1',
    'trainerName': 'Omar',
    'note': 'كملي معايا',
    'recommendedSessions': 12,
    'createdAt': '2026-12-01T10:00:00Z',
  };

/// The member was just added at the desk: no package, no sessions, no messages.
void _nothingYet(GymServer server) {
  const kept = {ApiEndpoints.profile, ApiEndpoints.featureFlagsMe, ApiEndpoints.progressDashboard};
  final journey = {'userId': 'user-1', 'entries': <dynamic>[]};
  for (final path in server.answers.keys.toList()) {
    if (!kept.contains(path)) server.answers[path] = <dynamic>[];
  }
  server.answers
    ..[ApiEndpoints.progressJourney] = journey
    ..[ApiEndpoints.myPlan] = {'plan': null}
    ..[ApiEndpoints.packageInterestMine] = {'pending': false}
    ..[ApiEndpoints.myExerciseProgress] = {'summary': <String, dynamic>{}, 'days': [], 'exercises': [], 'sessions': []};
}

/// Opens every screen, and every tab on it, and reads all of it.
Future<void> _visitAll(WidgetTester tester, MemberApp app, {bool titles = false}) async {
  final wrong = <String>[];
  for (final MapEntry(key: path, value: title) in _screens.entries) {
    await app.go(tester, path);
    if (titles) expect(find.text(title), findsWidgets, reason: 'the title on $path');
    wrong.addAll(problemsOn(tester, app).map((p) => '$path: $p'));
    for (var tab = 1; tab < find.byType(Tab).evaluate().length; tab++) {
      await app.tap(tester, find.byType(Tab).at(tab));
      wrong.addAll(problemsOn(tester, app).map((p) => '$path tab $tab: $p'));
    }
  }
  expect(wrong.toSet().join('\n'), isEmpty);
}
