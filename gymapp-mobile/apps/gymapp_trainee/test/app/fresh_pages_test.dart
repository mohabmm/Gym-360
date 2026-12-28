import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../integration/helpers/diet_day.dart';
import 'member_app.dart';

/// A page never goes on showing yesterday's numbers: it is read again when a notice opens it, when
/// the net comes back, and when it could not be loaded the last time.
void main() {
  MemberApp.setUpPhone();
  group('a notice pressed inside the app', _noticeTests);
  group('the net was gone', _netTests);
  group('the gym removed the member while the app was open', _removedTests);

  memberTest('a meal ticked on the diet page is in the food log at once', (tester, app) async {
    app.server.answers.addAll({ApiEndpoints.myMealsToday: (_) => DietDay.three().today()});
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    await app.go(tester, AppRoutes.home);
    final before = app.server.reads(ApiEndpoints.foodLog);

    await app.tap(tester, find.text('أكلتها').first);
    await app.go(tester, AppRoutes.nutrition);

    expect(app.server.reads(ApiEndpoints.foodLog), greaterThan(before));
  });
}

void _packagesLeft(MemberApp app, int left) => app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'remainingSessions': left},
      ],
    };

void _noticeTests() {
  memberTest('"the session went back to your package" opens the new number, not the old one', (tester, app) async {
    app.server.answers[ApiEndpoints.notifications] = {
      'items': [notificationJson(route: AppRoutes.membership)],
    };
    await app.open(tester);
    expect(find.textContaining('باقي 7'), findsWidgets);
    await app.tap(tester, find.byTooltip('الإشعارات'));
    _packagesLeft(app, 8);

    await app.tap(tester, find.text('تذكير بالحصة'));

    expect(app.at, AppRoutes.membership);
    expect(find.textContaining('باقي 7'), findsNothing);
    expect(find.textContaining('8'), findsWidgets);
  });

  memberTest('the bell opens a list with the notice that came since the last look', (tester, app) async {
    await app.open(tester);
    await app.tap(tester, find.byTooltip('الإشعارات'));
    await app.go(tester, AppRoutes.home);
    app.server.answers[ApiEndpoints.notifications] = {
      'items': [
        {...notificationJson(id: 'new'), 'titleAr': 'الحصة اتلغت'},
        notificationJson(),
      ],
    };

    await app.tap(tester, find.byTooltip('الإشعارات'));

    expect(find.text('الحصة اتلغت'), findsOneWidget);
  });
}

void _netTests() {
  memberTest('pages that failed load by themselves once the net is back', (tester, app) async {
    await app.open(tester);
    app.server.offline = true;
    await app.go(tester, AppRoutes.notifications);
    expect(find.text('تذكير بالحصة'), findsNothing);

    app.server.offline = false;
    await tester.pump(const Duration(seconds: 20));
    await MemberApp.settle(tester);

    expect(find.text('تذكير بالحصة'), findsOneWidget);
  });

  memberTest('a page that failed asks again when it is opened again', (tester, app) async {
    await app.open(tester);
    app.server.refuse(ApiEndpoints.notifications, 500);
    await app.go(tester, AppRoutes.notifications);
    await app.go(tester, AppRoutes.more);
    app.server.recover(ApiEndpoints.notifications);

    await app.go(tester, AppRoutes.notifications);

    expect(find.text('تذكير بالحصة'), findsOneWidget);
  });
}

void _removedTests() {
  final active = (member()['gymMemberships'] as List).single as Map<String, dynamic>;

  Future<void> openRemoved(WidgetTester tester, MemberApp app, Map<String, dynamic> profile) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.membership);
    expect(find.textContaining('7'), findsWidgets);
    app.server.answers[ApiEndpoints.profile] = profile;
    app.server.refuse(ApiEndpoints.myPackages, 403, 'NOT_A_MEMBER_OF_GYM');
    await app.leaveAndComeBack(tester);
  }

  memberTest('they are told so instead of the sessions they no longer have', (tester, app) async {
    await openRemoved(tester, app, {
      ...member(),
      'gymId': null,
      'gymMemberships': [
        {...active, 'isActive': false}
      ]
    });

    expect(app.at, AppRoutes.home);
    expect(find.text('عضويتك في الجيم مش شغالة دلوقتي'), findsOneWidget);
    expect(find.byKey(const Key('journey_sessions_left')), findsNothing);
    await app.go(tester, AppRoutes.membership);
    expect(find.textContaining('باقي'), findsNothing);
  });

  memberTest('another gym that took them in is the one on the screen', (tester, app) async {
    app.server.answers[ApiEndpoints.gymBranding(const GymId('gym-2'))] = {'gymId': 'gym-2', 'primaryColor': '#0E7490'};
    await app.open(tester);
    app.server.answers[ApiEndpoints.profile] = {
      ...member(),
      'gymId': 'gym-2',
      'gymMemberships': [
        {...active, 'isActive': false},
        {...active, 'gymId': 'gym-2', 'assignedTrainerName': 'Tarek'}
      ],
    };
    app.server.answers[ApiEndpoints.myPackages] = (request) => request.header('X-Gym-Id') == 'gym-2'
        ? {
            'items': [
              {...runningPackageJson(), 'trainerName': 'Tarek', 'remainingSessions': 3}
            ],
          }
        : const Refusal(403, 'NOT_A_MEMBER_OF_GYM');
    await app.leaveAndComeBack(tester);

    expect(app.at, AppRoutes.home);
    expect(find.textContaining('Tarek'), findsWidgets);
    expect(find.textContaining('باقي 3'), findsWidgets);
  });
}
