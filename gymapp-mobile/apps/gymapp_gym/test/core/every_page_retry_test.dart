import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/desk_jobs.dart' show settle;
import '../helpers/gym_answers.dart';

/// Every page that is a list or a record read from the server. (Branding is read when the app
/// opens: its own test covers it.)
const _pages = [
  RoutePaths.members,
  '/members/$kMemberId',
  '/members/$kMemberId/edit',
  RoutePaths.trainers,
  RoutePaths.pendingTrainers,
  '/trainers/$kCoachId',
  RoutePaths.classes,
  '/classes/$kClassId',
  RoutePaths.exercises,
  RoutePaths.customExercises,
  RoutePaths.checkInLog,
  RoutePaths.packageTemplates,
  RoutePaths.activePackages,
  RoutePaths.revenueDashboard,
  RoutePaths.announcements,
  RoutePaths.coachLeaderboard,
  '/gamification/ratings/$kCoachId',
  RoutePaths.moderateTestimonials,
  RoutePaths.moderateStories,
  RoutePaths.memberLeaderboard,
  RoutePaths.staff,
  RoutePaths.amenities,
  RoutePaths.notificationSettings,
  RoutePaths.seasonalHours,
  RoutePaths.gymSections,
  RoutePaths.sessionPolicies,
  RoutePaths.kioskPin,
  RoutePaths.testingMode,
  RoutePaths.ptTrials,
  RoutePaths.ptReview,
  RoutePaths.ptDashboard,
  RoutePaths.ptInterests,
  RoutePaths.ptChallenge,
];

void main() {
  useDeskPhone();
  _pullTests();

  // On a coach's page "try again" read the same failure again until the desk left the page.
  testWidgets('with the server down every page says it did not load, never that it is empty; "try again" then brings it', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.start();
    final wrong = <String>[];
    for (final page in _pages) {
      app.connected(false);
      await app.go(page);
      if (find.byType(EmptyState).evaluate().isNotEmpty) wrong.add('$page reads as empty');
      final failures = tester.widgetList<AppErrorWidget>(find.byType(AppErrorWidget)).toList();
      final other = find.text('إعادة المحاولة');
      if (failures.isEmpty && other.evaluate().isEmpty) wrong.add('$page does not say it failed');

      app.connected(true);
      if (failures.isNotEmpty) {
        failures.first.onRetry!();
      } else if (other.evaluate().isNotEmpty) {
        await app.tap(other.last);
      }
      await settle(tester);
      if (find.byType(AppErrorWidget).evaluate().isNotEmpty) wrong.add('$page stays failed');
      await app.go(RoutePaths.addStaff);
    }
    expect(wrong, isEmpty);
    await app.close();
  });
}

/// Pull-to-refresh is the only way to see what another desk just changed.
void _pullTests() {
  testWidgets('pulling a page down shows what the server has now', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.start();
    final stale = <String>[];
    for (final page in const [
      RoutePaths.members,
      '/members/$kMemberId',
      RoutePaths.trainers,
      '/trainers/$kCoachId',
      RoutePaths.classes,
      '/classes/$kClassId',
      RoutePaths.checkInLog,
      RoutePaths.packageTemplates,
      RoutePaths.activePackages,
      RoutePaths.announcements,
      RoutePaths.staff,
      RoutePaths.seasonalHours,
      RoutePaths.moderateTestimonials,
      RoutePaths.coachLeaderboard,
      RoutePaths.memberLeaderboard,
      '/gamification/ratings/$kCoachId',
      RoutePaths.exercises,
      RoutePaths.ptTrials,
      RoutePaths.ptReview,
      RoutePaths.ptInterests,
      RoutePaths.ptChallenge,
    ]) {
      await app.go(page);
      app.server.api.adapter.recorded.clear();
      final pull = tester.widgetList<RefreshIndicator>(find.byType(RefreshIndicator)).firstOrNull;
      if (pull != null) unawaited(pull.onRefresh());
      await settle(tester);
      if (app.server.reads.isEmpty) stale.add(page);
    }
    expect(stale, isEmpty);
    await app.close();
  });
}
