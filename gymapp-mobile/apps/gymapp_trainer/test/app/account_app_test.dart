import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';
import 'package:gymapp_trainer/features/auth/presentation/screens/register_screen.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The coach's own account in the whole app: registering, the login's answers, the profile, the
/// settings and the ratings clients gave.
late TestApiClient t;

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('registering', _registerTests);
  group('signing in', _loginTests);
  group('waiting for a gym', _waitingTests);
  group('profile', _profileTests);
  group('settings', _settingsTests);
  group('ratings', _ratingTests);
}

/// The register page on a small phone, filled in as in [changes].
Future<CoachApp> _filled(WidgetTester tester, {Map<String, String> changes = const {}}) async {
  final app = await openCoachApp(tester, t, phone: const Size(375, 667));
  await app.go(AppRoutes.register);
  final fields = {
    'First Name': 'Omar',
    'Last Name': 'Hassan',
    'Email': 'omar@test.local',
    'Password': 'p@ss1234',
    'Confirm Password': 'p@ss1234',
    ...changes,
  };
  for (final MapEntry(key: label, value: text) in fields.entries) {
    await _scrollTo(tester, find.text(label));
    await fillFields(tester, {label: text});
  }
  return app;
}

final _registerButton = find.widgetWithText(AppButton, 'Register');

Future<void> _pressRegister(WidgetTester tester) async {
  await _scrollTo(tester, _registerButton);
  await tapAndSettle(tester, _registerButton);
}

void _registerTests() {
  setUp(() => t.storage.clearAll());

  testWidgets('what is missing is said where the coach is looking, and nothing is sent', (tester) async {
    final app = await _filled(tester);
    await _pressRegister(tester);

    expect(find.text('You must accept the data processing policy').hitTestable(), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.register), isEmpty);

    await tapAndSettle(tester, find.byType(CheckboxListTile).first);
    expect(find.text('You must accept the data processing policy'), findsNothing, reason: 'it was just accepted');
  });
  _wrongFieldTests();

  testWidgets('with everything in place the coach waits for a gym', (tester) async {
    t.adapter.onPost(ApiEndpoints.register,
        respond: (_) => t.adapter.ok({
              ...Samples.authResponse(),
              'user': {...Samples.trainerUser(), 'gymId': null, 'gymMemberships': <Object>[]},
            }));
    final app = await _filled(tester);
    await _scrollTo(tester, find.byType(CheckboxListTile).first);
    await tapAndSettle(tester, find.byType(CheckboxListTile).first);
    await _pressRegister(tester);

    final sent = app.sent('POST', ApiEndpoints.register).single!;
    expect((sent['role'], sent['dataProcessingConsent'], sent['marketingConsent']), ('Trainer', true, false));
    expect(app.at, AppRoutes.pendingApproval);
  });
}

void _wrongFieldTests() {
  testWidgets('a wrong phone number is marked on its own field', (tester) async {
    final app = await _filled(tester, changes: {'Phone (optional)': '01012'});
    await _pressRegister(tester);

    expect(find.text('This phone number is not right'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.register), isEmpty);
  });

  testWidgets('a short or different password and a wrong email are marked', (tester) async {
    final app = await _filled(tester, changes: {'Email': 'omar', 'Password': 'short', 'Confirm Password': 'other', 'Last Name': ''});
    await _pressRegister(tester);
    for (final mark in ['Invalid email', 'At least 8 characters', 'Passwords do not match', 'Required']) {
      expect(find.text(mark), findsOneWidget);
    }
    expect(app.sent('POST', ApiEndpoints.register), isEmpty);
    expect(find.byType(RegisterScreen), findsOneWidget);
  });
}

void _loginTests() {
  setUp(() => t.storage.clearAll());

  Future<void> signIn(WidgetTester tester, {String email = 'coach@test.local', String password = 'p@ss1234'}) async {
    await fillFields(tester, {'Email': email, 'Password': password});
    await tapAndSettle(tester, find.text('Sign In'));
  }

  testWidgets('a wrong password is said, and goes away on the next try', (tester) async {
    var right = false;
    t.adapter.onPost(ApiEndpoints.login,
        respond: (_) => right ? t.adapter.ok(Samples.authResponse()) : t.adapter.error(401, code: 'UNAUTHORIZED'));
    final app = await openCoachApp(tester, t);
    await signIn(tester);
    expect(find.text('Incorrect email or password.'), findsOneWidget);
    expect(app.at, AppRoutes.login);

    right = true;
    await signIn(tester);
    expect(app.at, AppRoutes.home);
  });

  testWidgets('a member is sent to the member app', (tester) async {
    t.adapter.onPost(ApiEndpoints.login,
        respond: (_) => t.adapter.ok({
              ...Samples.authResponse(),
              'user': {...Samples.trainerUser(), 'role': 'Trainee'},
            }));
    final app = await openCoachApp(tester, t);
    await signIn(tester);
    expect(find.textContaining('This is a trainee account'), findsOneWidget);
    expect(app.at, AppRoutes.login);
  });

  testWidgets('an empty or wrong email is marked and nothing is sent', (tester) async {
    final app = await openCoachApp(tester, t);
    await signIn(tester, email: 'coach', password: '');
    expect(find.text('Invalid email address'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.login), isEmpty);
  });
}

void _waitingTests() {
  testWidgets('checking again says it is still waiting, then opens the app once a gym took the coach in', (tester) async {
    var taken = false;
    t.adapter.onGet(ApiEndpoints.profile,
        respond: (_) =>
            t.adapter.ok(taken ? Samples.trainerUser() : {...Samples.trainerUser(), 'gymId': null, 'gymMemberships': <Object>[]}));
    final app = await openCoachApp(tester, t);
    final check = find.byKey(const ValueKey('check-approval'));
    await tapAndSettle(tester, check);
    expect(app.at, AppRoutes.pendingApproval);

    taken = true;
    await tapAndSettle(tester, check);
    expect(app.at, AppRoutes.home);
  });
}

void _profileTests() {
  Future<CoachApp> save(WidgetTester tester, {required String phone}) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.profile);
    await fillFields(tester, {'Phone Number': phone});
    await tapAndSettle(tester, find.text('Save Changes'));
    return app;
  }

  testWidgets('a phone that was emptied is not called saved: the server would keep the old one', (tester) async {
    final app = await save(tester, phone: '');
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(app.sent('PUT', ApiEndpoints.profile), isEmpty);
  });

  testWidgets('a coach who gave no phone does not see the number the server made up for them', (tester) async {
    t.adapter.onGet(ApiEndpoints.profile, respond: (_) => t.adapter.ok({...Samples.trainerUser(), 'phone': '+9991234567890'}));
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.profile);
    expect(find.textContaining('+999'), findsNothing);
  });

  testWidgets('a phone the server refuses is named as the reason, in Arabic', (tester) async {
    await openPhoneStores(locale: 'ar');
    t.adapter.onPut(ApiEndpoints.profile,
        respond: (_) => t.adapter.error(400, code: 'User.InvalidPhoneNumber', message: 'The provided phone number is not valid.'));
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.profile);
    await fillFields(tester, {'رقم الهاتف': '123'});
    await tapAndSettle(tester, find.text('حفظ التغييرات'));
    expect(find.text('رقم الموبايل مش مكتوب صح.'), findsOneWidget);
  });
}

void _settingsTests() {
  MaterialApp shown(WidgetTester tester) => tester.widget<MaterialApp>(find.byType(MaterialApp));

  testWidgets('the look changes at once to each choice', (tester) async {
    final app = await openCoachApp(tester, t, phone: const Size(430, 500));
    await app.go(AppRoutes.settings);
    var now = shown(tester).themeMode == ThemeMode.system ? 'System' : 'Light';
    for (final (choice, mode) in [('Dark', ThemeMode.dark), ('Light', ThemeMode.light), ('System', ThemeMode.system)]) {
      await tapAndSettle(tester, find.text(now));
      await tapAndSettle(tester, find.widgetWithText(ListTile, choice).last);
      expect(shown(tester).themeMode, mode);
      expect(find.text(choice), findsOneWidget, reason: 'Settings names the look in use');
      now = choice;
    }
  });

  testWidgets('switching to Arabic turns the whole app, and back', (tester) async {
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.settings);
    await tapAndSettle(tester, find.byType(Switch).first);
    expect(find.widgetWithText(AppBar, 'الإعدادات'), findsOneWidget);
    await tapAndSettle(tester, find.byType(Switch).first);
    expect(find.widgetWithText(AppBar, 'Settings'), findsOneWidget);
  });

  testWidgets('test mode is only mentioned while the gym has it on', (tester) async {
    var on = true;
    t.adapter.onGet(ApiEndpoints.gymTestingMode(kGym), respond: (_) => t.adapter.ok({'enabled': on}));
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.settings);
    expect(find.text('Controlled by gym staff app'), findsOneWidget);

    on = false;
    await tapAndSettle(tester, find.text('Controlled by gym staff app'));
    expect(find.text('Controlled by gym staff app'), findsNothing);
  });

  testWidgets('a copy of the data that could not be made says so', (tester) async {
    t.adapter.onGet(ApiEndpoints.myData, respond: (_) => t.adapter.error(500));
    final app = await openCoachApp(tester, t);
    await app.go(AppRoutes.settings);
    await tapAndSettle(tester, find.text('Download My Data'));
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
  });

  testWidgets('only the notifications of what the gym has can be switched', (tester) async {
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.communicationChat});
    await app.go(AppRoutes.settings);
    expect(find.text('Message Notifications'), findsOneWidget);
    expect(find.text('Booking Notifications'), findsNothing);
  });
}

void _ratingTests() {
  testWidgets('a rating that did not load comes with everything else on Retry', (tester) async {
    var broken = true;
    t.adapter.onGet(ApiEndpoints.trainerPublicProfile(kTrainer),
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(Samples.trainerPublicProfile()));
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.ptCoachRatings});
    await app.go(AppRoutes.myRatings);
    expect(find.text('No testimonials yet'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry').last);
    expect(find.text('4.7'), findsOneWidget);
    expect(find.text('Great coach!'), findsOneWidget);
  });
}
