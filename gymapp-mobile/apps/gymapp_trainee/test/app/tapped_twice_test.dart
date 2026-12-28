import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../helpers/member_screen.dart' show fillFields;
import 'member_app.dart';

/// Taps the place of [button] twice while the server has not answered: what was there may be a
/// spinner by the second tap.
Future<void> _tapTwice(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  final place = tester.getCenter(button);
  for (var i = 0; i < 2; i++) {
    await tester.tapAt(place);
    await MemberApp.settle(tester);
  }
}

/// On a slow line a member taps again. The gym must get one request, not two.
void main() {
  MemberApp.setUpPhone();

  for (final (what, from, button, path) in [
    (
      'the rating of a session',
      '/schedule/feedback/x4',
      () => find.byType(FilledButton),
      ApiEndpoints.sessionMemberLog(const SessionId('x4')),
    ),
    (
      'how a session felt',
      '/more/exercise-progress/session/s3',
      () => find.byKey(const Key('feel_3')),
      ApiEndpoints.sessionMemberLog(const SessionId('s3')),
    ),
    (
      'the request to renew',
      AppRoutes.membership,
      () => find.byType(InterestButton).first,
      ApiEndpoints.packageInterest,
    ),
  ]) {
    memberTest('$what goes once when tapped twice', (tester, app) async {
      app.server.answers
        ..[ApiEndpoints.myPackages] = {
          'items': [
            {...runningPackageJson(), 'remainingSessions': 1},
          ],
        }
        ..[ApiEndpoints.packageTemplates] = <dynamic>[]
        ..[ApiEndpoints.sessionById(const SessionId('x4'))] = {
          ...sessionDetailJson('x4'),
          'memberLog': {'id': 'm1', 'perceivedExertion': 5},
        };
      await app.open(tester);
      await app.go(tester, from);
      if (from.contains('feedback')) await app.tap(tester, find.byKey(const Key('star_4')));
      final answer = app.server.hold('POST', path);

      await _tapTwice(tester, button());

      expect(app.server.sent('POST', path), hasLength(1));
      answer();
      await MemberApp.settle(tester);
    });
  }

  memberTest('signing in is asked once when tapped twice', (tester, app) async {
    await app.open(tester, signedIn: false);
    await fillFields(tester, {'البريد الإلكتروني': 'member@test.local', 'كلمة المرور': 'secret-1'});
    final answer = app.server.hold('POST', ApiEndpoints.login);

    await _tapTwice(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));

    expect(app.server.sent('POST', ApiEndpoints.login), hasLength(1));
    answer();
    await MemberApp.settle(tester);
    expect(app.at, AppRoutes.home);
  });
}
