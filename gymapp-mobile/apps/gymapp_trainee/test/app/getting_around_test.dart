import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/communication/presentation/widgets/notification_bell.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/pt_sessions_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/upcoming_sessions_screen.dart';

import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('the bar at the bottom', _bottomBarTests);
  group('the way back', _wayBackTests);
  group('a feature the gym has switched off', _featureTests);
  group('a gym whose own subscription is stopped', _suspendedTests);
  group('the finished free trial', _trialTests);
  group('a tapped notification', _pushTests);
}

/// The names on the bottom bar, in order.
List<String> _bar(WidgetTester tester) =>
    tester.widgetList<NavigationDestination>(find.byType(NavigationDestination)).map((d) => d.label).toList();

/// The name lit on the bottom bar.
String _lit(WidgetTester tester) => _bar(tester)[tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex];

void _bottomBarTests() {
  memberTest('a PT gym gets four tabs, and each opens its screen and stays lit on the screens inside it', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.open(tester);
    expect(_bar(tester), ['الرئيسية', 'التقدم', 'حصصي', 'المزيد']);
    expect(_lit(tester), 'الرئيسية');

    for (final (tab, address, inside) in const [
      ('التقدم', AppRoutes.progress, AppRoutes.logMeasurements),
      ('حصصي', AppRoutes.schedule, '/schedule/sessions/s3'),
      ('المزيد', AppRoutes.more, AppRoutes.settings),
      ('الرئيسية', AppRoutes.home, PlanRoutes.plan),
    ]) {
      await app.tap(tester, find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      expect((app.at, _lit(tester)), (address, tab));

      await app.go(tester, inside);
      expect(_lit(tester), tab, reason: inside);
    }
  });

  memberTest('a gym that also gives workouts gets their tab, second', (tester, app) async {
    await app.open(tester);

    expect(_bar(tester), ['الرئيسية', 'التمارين', 'التقدم', 'حصصي', 'المزيد']);
  });

  for (final (booking, screen, name) in const [
    (true, UpcomingSessionsScreen, 'the bookings'),
    (false, PtSessionsScreen, 'the sessions the coach logged'),
  ]) {
    memberTest('"My sessions" shows $name where booking is ${booking ? 'on' : 'off'}', (tester, app) async {
      if (!booking) app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
      await app.open(tester);

      await app.go(tester, AppRoutes.schedule);

      expect(find.byType(screen), findsOneWidget);
    });
  }
}

void _wayBackTests() {
  Future<void> goBack(WidgetTester tester, MemberApp app) => app.tap(tester, find.byType(BackButton));

  for (final (name, address) in const [('خطتي', PlanRoutes.plan), ('الإعدادات', AppRoutes.settings)]) {
    memberTest('"$name" opened from "More" has an arrow back to "More", which stays lit', (tester, app) async {
      app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
      await app.open(tester);
      await app.go(tester, AppRoutes.more);

      await app.tap(tester, find.text(name));
      expect((app.at, _lit(tester)), (address, 'المزيد'));

      await goBack(tester, app);
      expect(app.at, AppRoutes.more);
    });
  }

  memberTest('the notices opened from the bell on home go back to home', (tester, app) async {
    await app.open(tester);
    await app.tap(tester, find.byType(NotificationBell));

    await goBack(tester, app);

    expect(app.at, AppRoutes.home);
  });
}

void _featureTests() {
  memberTest('cannot be reached by a link: the member lands on home', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.open(tester);

    for (final address in [AppRoutes.workouts, AppRoutes.chat, AppRoutes.bookSession, AppRoutes.leaderboard, AppRoutes.checkin]) {
      await app.go(tester, address);
      expect(app.at, AppRoutes.home, reason: address);
    }
  });

  memberTest('closes the screen that is open once the app hears of it', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.announcements);
    expect(app.at, AppRoutes.announcements);

    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.leaveAndComeBack(tester);

    expect(app.at, AppRoutes.home);
  });

  memberTest('coaches keep their plans to themselves: the plan and its days open nowhere and are not in the menu',
      (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] =
        flags({for (final key in FeatureFlagKeys.ptModuleDefaults) key: key != FeatureFlagKeys.ptPlanAssignment});
    await app.open(tester);

    for (final address in [PlanRoutes.plan, PlanRoutes.day('w1a')]) {
      await app.go(tester, address);
      expect(app.at, AppRoutes.home, reason: address);
    }
    await app.go(tester, AppRoutes.more);
    expect(find.text('خطتي'), findsNothing);
    expect(find.text('باقاتي'), findsOneWidget);
  });

  memberTest('is remembered: opening the app with no signal does not bring it back', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] =
        flags({for (final key in FeatureFlagKeys.ptModuleDefaults) key: key != FeatureFlagKeys.ptPackages});
    await app.open(tester);
    app.server.refuse(ApiEndpoints.featureFlagsMe, 503);

    await app.restart(tester);
    await app.go(tester, AppRoutes.membership);

    expect(app.at, AppRoutes.home);
  });
}

void _suspendedTests() {
  final notice = find.textContaining('التطبيق مش شغال في الجيم بتاعك دلوقتي');

  memberTest('says so once, in place of an error on every screen, until the gym is back', (tester, app) async {
    app.server.refuse(ApiEndpoints.myPackages, 403, 'GYM_SUSPENDED');
    await app.open(tester);
    expect(notice, findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    app.server.recover(ApiEndpoints.myPackages);
    await app.leaveAndComeBack(tester);

    expect(notice, findsNothing);
    expect(find.text('باقي 7 من 10 حصص'), findsOneWidget);
  });

  memberTest('"try again" opens the app once the gym is back', (tester, app) async {
    app.server.refuse(ApiEndpoints.myPackages, 403, 'GYM_SUSPENDED');
    await app.open(tester);
    await app.tap(tester, find.text('جرّب تاني'));
    expect(notice, findsOneWidget);

    app.server.recover(ApiEndpoints.myPackages);
    await app.tap(tester, find.text('جرّب تاني'));

    expect(notice, findsNothing);
  });

  memberTest('any other refusal is not a stopped gym', (tester, app) async {
    app.server.refuse(ApiEndpoints.myPackages, 403, 'FORBIDDEN');
    await app.open(tester);

    expect(notice, findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}

void _trialTests() {
  void onlyTheTrial(GymServer server) => server.answers[ApiEndpoints.myPackages] = {
        'items': [trialPackageJson()],
      };

  memberTest('opens "Trial complete" by itself, once: not again the next time the app is opened', (tester, app) async {
    onlyTheTrial(app.server);
    await app.open(tester);
    expect(app.at, AppRoutes.trialComplete);
    expect(find.text('خلصت التجربة 🎉'), findsOneWidget);

    await app.restart(tester);

    expect(app.at, AppRoutes.home);
  });

  memberTest('does not interrupt a member who already bought a package', (tester, app) async {
    await app.open(tester);

    expect(app.at, AppRoutes.home);
  });

  memberTest('does not open where members cannot ask for a package from the app', (tester, app) async {
    onlyTheTrial(app.server);
    app.server.answers[ApiEndpoints.featureFlagsMe] =
        flags({for (final key in FeatureFlagKeys.ptModuleDefaults) key: key != FeatureFlagKeys.ptPackageInterest});
    await app.open(tester);
    await app.restart(tester);

    expect(app.at, AppRoutes.home);
  });
}

void _pushTests() {
  for (final (signal, status) in [('with signal', null), ('on a weak signal', 503)]) {
    memberTest('opens what it is about when it wakes the closed app $signal', (tester, app) async {
      await app.open(tester);
      if (status != null) app.server.refuse(ApiEndpoints.profile, status);
      app.pushes.openedFrom = '/more/exercise-progress/session/s3';

      await app.restart(tester);

      expect(app.at, '/more/exercise-progress/session/s3');
    });
  }

  memberTest('opens what it is about, freshly loaded', (tester, app) async {
    await app.open(tester);
    final before = app.server.reads(ApiEndpoints.myExerciseProgress);

    app.pushes.tap('/more/exercise-progress/session/s3');
    await MemberApp.settle(tester);

    expect(app.at, '/more/exercise-progress/session/s3');
    expect(app.server.reads(ApiEndpoints.myExerciseProgress), before + 1);
  });
}
