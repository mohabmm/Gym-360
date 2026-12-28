import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/login_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

late TestApiClient t;

final _screen = find.text('اختار كلمة مرور جديدة');

/// Coach Omar, on the password the gym gave him; [canSkip] is the super admin's switch.
Map<String, Object?> _omar({bool canSkip = true, String? gymId = 'gym-1'}) => {
      ...Samples.trainerUser(),
      'gymId': gymId,
      if (gymId == null) 'gymMemberships': <Object>[],
      'onFirstPassword': true,
      'canSkipNewPassword': canSkip,
    };

void _signsInAs(Map<String, Object?> coach) => t.adapter.onPost(
      ApiEndpoints.login,
      respond: (_) => t.adapter.ok({'accessToken': 'a', 'refreshToken': 'r', 'expiresAt': '2027-12-28T00:00:00Z', 'user': coach}),
    );

Future<CoachApp> _signIn(WidgetTester tester) async {
  await t.storage.clearAll();
  final app = await openCoachApp(tester, t);
  await tester.enterText(find.byType(TextFormField).at(0), 'coach@test.local');
  await tester.enterText(find.byType(TextFormField).at(1), 'reception-1');
  await tester.tap(find.widgetWithText(AppButton, 'تسجيل الدخول'));
  await app.settle();
  return app;
}

Future<void> _press(WidgetTester tester, CoachApp app, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await app.settle();
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores(locale: 'ar');
    t.adapter.onPost(ApiEndpoints.changePassword, respond: (_) => t.adapter.ok(null));
  });

  testWidgets('a new coach chooses their own password before the home, and is in after it', (tester) async {
    _signsInAs(_omar(canSkip: false));
    final app = await _signIn(tester);
    expect(_screen, findsOneWidget);
    expect(find.text('تخطي'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, 'mine-now-9');
    await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
    await _press(tester, app, 'حفظ');

    final sent = app.sent('POST', ApiEndpoints.changePassword).single;
    expect((sent?['currentPassword'], sent?['newPassword'], sent?['refreshToken']), ('reception-1', 'mine-now-9', 'r'));
    expect(_screen, findsNothing);
    expect(app.at, AppRoutes.home);
  });

  testWidgets('skipping opens the home', (tester) async {
    _signsInAs(_omar());
    final app = await _signIn(tester);

    await _press(tester, app, 'تخطي');

    expect(app.at, AppRoutes.home);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('a coach still waiting for a gym is asked too', (tester) async {
    _signsInAs(_omar(gymId: null));
    final app = await _signIn(tester);
    expect(_screen, findsOneWidget);

    await _press(tester, app, 'تخطي');

    expect(app.at, AppRoutes.pendingApproval);
  });
}
