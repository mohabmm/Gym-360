import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../phone/session_fixtures.dart';
import 'member_app.dart';

/// A-11: the desk took the member off the gym's list. Home said so, and every other page answered
/// "something went wrong (INTERNAL_ERROR)", with a button that never helped.
void main() {
  MemberApp.setUpPhone();

  for (final (page, address) in [
    ('my packages', AppRoutes.membership),
    ('the notices', AppRoutes.notifications),
    ('the progress page', AppRoutes.progress),
  ]) {
    memberTest('$page says that they are not in the gym now, and whom to ask', (tester, app) async {
      final before = member();
      app.server.answers[ApiEndpoints.profile] = {
        ...before,
        'gymMemberships': [
          {...(before['gymMemberships'] as List).first as Map<String, dynamic>, 'isActive': false},
        ],
      };
      for (final refused in [
        ApiEndpoints.myPackages,
        ApiEndpoints.notifications,
        ApiEndpoints.sessions,
        ApiEndpoints.myExerciseProgress,
        ApiEndpoints.progressJourney,
        ApiEndpoints.progressDashboard,
      ]) {
        app.server.refuse(refused, 500, 'INTERNAL_ERROR');
      }
      await app.open(tester);
      await app.go(tester, address);

      expect(find.textContaining('عضويتك في الجيم مش شغالة دلوقتي').hitTestable(), findsWidgets);
      expect(find.textContaining('INTERNAL_ERROR'), findsNothing);
      expect(find.text('إعادة المحاولة'), findsNothing, reason: 'trying again never helps');
    });
  }

  memberTest('a server in trouble is said in words, without its code', (tester, app) async {
    app.server.refuse(ApiEndpoints.myPackages, 500, 'INTERNAL_ERROR');
    await app.open(tester);
    await app.go(tester, AppRoutes.membership);
    expect(find.textContaining('ماقدرناش نحمّل باقاتك'), findsOneWidget);
    expect(find.byType(AppErrorWidget), findsOneWidget);
    expect(find.textContaining('INTERNAL_ERROR'), findsNothing);
  });
}
