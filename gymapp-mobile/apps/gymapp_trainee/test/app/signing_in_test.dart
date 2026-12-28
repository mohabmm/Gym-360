import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/providers/nutrition_providers.dart';
import 'package:gymapp_trainee/features/plan/presentation/plan_routes.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../helpers/member_screen.dart' show fillFields;
import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('with nobody signed in', _signedOutTests);
  group('signing in', _signInTests);
  group('signing in', _refusedTests);
  group('a forgotten password', _forgottenPasswordTests);
  group('signing out', _signOutTests);
  group('signing out', _nextMemberTests);
}

Future<void> _signIn(WidgetTester tester, MemberApp app, {String email = 'member@test.local', String password = 'secret-1'}) async {
  await fillFields(tester, {'البريد الإلكتروني': email, 'كلمة المرور': password});
  await app.tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));
}

void _signedOutTests() {
  memberTest('every address of the app is the sign-in screen, and nothing is asked of the server', (tester, app) async {
    await app.open(tester, signedIn: false);

    // Members are added at the desk: the sign-up screens are closed too.
    for (final address in [AppRoutes.home, AppRoutes.membership, AppRoutes.settings, AppRoutes.register, AppRoutes.consent, AppRoutes.profileSetup, AppRoutes.linkGym]) {
      await app.go(tester, address);
      expect(app.at, AppRoutes.login, reason: address);
    }
    expect(app.server.http.recorded, isEmpty);
    expect(find.text('الجيم هو اللي بيعمل حسابك. اسأل موظف الاستقبال.'), findsOneWidget);
  });

  // The server refuses whoever asks for a gym's features without a login; the app took that for
  // the end of a session nobody had.
  memberTest('a new member who fetches their password from another app is not told they were signed out', (tester, app) async {
    app.server.refuse(ApiEndpoints.featureFlagsMe, 401);
    await app.open(tester, signedIn: false);
    await fillFields(tester, {'البريد الإلكتروني': 'member@test.local'});

    await app.leaveAndComeBack(tester);
    await tester.pump(FeatureFlagsController.interval);
    await tester.pump();

    expect(find.textContaining('تم تسجيل خروجك'), findsNothing);
    expect(find.text('member@test.local'), findsOneWidget);
    expect(app.server.http.recorded, isEmpty);
  });

  memberTest('the member who signs in never sees the sign-in screen again, even from its address', (tester, app) async {
    await app.open(tester);

    await app.go(tester, AppRoutes.login);

    expect(app.at, AppRoutes.home);
  });
}

void _signInTests() {
  memberTest('opens the member\'s home with their gym\'s features and packages', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.open(tester, signedIn: false);

    await _signIn(tester, app, email: '  member@test.local ');

    final sent = app.server.sent('POST', ApiEndpoints.login).single as Map;
    expect((sent['email'], sent['password']), ('member@test.local', 'secret-1'));
    expect(app.at, AppRoutes.home);
    expect(find.text('باقي 7 من 10 حصص'), findsOneWidget);
    expect(app.server.reads(ApiEndpoints.featureFlagsMe), 1);
    expect(find.text('التمارين'), findsNothing, reason: 'this gym has no workouts tab');
  });

  // Nothing loaded for them until they closed the app and opened it again.
  memberTest('works when only the profile names the member\'s gym', (tester, app) async {
    final reply = app.server.replies['POST ${ApiEndpoints.login}'] as Map;
    app.server.replies['POST ${ApiEndpoints.login}'] = {
      ...reply,
      'user': {...member(), 'gymId': null, 'gymMemberships': null},
    };
    await app.open(tester, signedIn: false);

    await _signIn(tester, app);

    expect(find.text('باقي 7 من 10 حصص'), findsOneWidget);
  });

  memberTest('a coach\'s account is told this app is for members, and is not signed in', (tester, app) async {
    final reply = app.server.replies['POST ${ApiEndpoints.login}'] as Map;
    app.server.replies['POST ${ApiEndpoints.login}'] = {...reply, 'user': {...member(), 'role': 'Trainer'}};
    await app.open(tester, signedIn: false);

    await _signIn(tester, app);

    expect(app.at, AppRoutes.login);
    expect(await app.storage.getAccessToken(), isNull);
    expect(find.text('الأبلكيشن ده للأعضاء بس. ادخل من الأبلكيشن الخاص بحسابك.'), findsOneWidget);
  });
}

void _refusedTests() {
  for (final (what, email, password, says) in const [
    ('nothing typed', '', '', ['البريد الإلكتروني مطلوب', 'كلمة المرور مطلوبة']),
    ('an address that is not one', 'mona', 'x', ['بريد إلكتروني غير صالح']),
  ]) {
    memberTest('$what is pointed out on the form, and nothing is sent', (tester, app) async {
      await app.open(tester, signedIn: false);

      await _signIn(tester, app, email: email, password: password);

      for (final line in says) {
        expect(find.text(line), findsOneWidget);
      }
      expect(app.server.sent('POST', ApiEndpoints.login), isEmpty);
    });
  }

  // The server's own words are English.
  for (final (why, status, code, says) in const [
    ('a wrong password', 401, 'User.InvalidCredentials', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'),
    ('an account the gym stopped', 403, 'User.AccountSuspended', 'حسابك موقوف. كلّم الاستقبال في الجيم.'),
    ('a deleted account', 403, 'User.AccountDeleted', 'الحساب ده اتمسح. كلّم الاستقبال في الجيم.'),
    ('a server in trouble', 500, 'ERROR', 'حصلت مشكلة. جرّب تاني بعد شوية.'),
  ]) {
    memberTest('refused for $why says so in Arabic, and the form is still there to try again', (tester, app) async {
      app.server.refuse(ApiEndpoints.login, status, code);
      await app.open(tester, signedIn: false);

      await _signIn(tester, app);
      expect(find.text(says), findsOneWidget);

      app.server.recover(ApiEndpoints.login);
      await app.tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));
      expect(app.at, AppRoutes.home);
    });
  }
}

void _forgottenPasswordTests() {
  Future<void> ask(WidgetTester tester, MemberApp app) async {
    await app.open(tester, signedIn: false);
    await fillFields(tester, {'البريد الإلكتروني': 'member@test.local'});
    await app.tap(tester, find.text('نسيت كلمة المرور؟'));
    await app.tap(tester, find.text('إرسال'));
  }

  Future<void> choose(WidgetTester tester, MemberApp app, {String code = '123456', String password = 'new-secret'}) async {
    await tester.enterText(find.byKey(const Key('reset_code')), code);
    await fillFields(tester, {'كلمة المرور الجديدة': password});
    await app.tap(tester, find.text('غيّر كلمة المرور'));
  }

  // The server mails a code. The app used to say "a link was sent" and had nowhere to type the code.
  memberTest('a code is mailed, and with it the member picks a new one', (tester, app) async {
    await ask(tester, app);
    expect(app.server.sent('POST', ApiEndpoints.forgotPassword), [
      {'email': 'member@test.local'},
    ]);

    await choose(tester, app);

    expect(app.server.sent('POST', ApiEndpoints.resetPassword), [
      {'email': 'member@test.local', 'code': '123456', 'newPassword': 'new-secret'},
    ]);
    expect(find.text('كلمة المرور اتغيّرت. سجّل دخولك بيها.'), findsOneWidget);
    expect(find.byKey(const Key('reset_code')), findsNothing);
  });

  memberTest('a wrong code says so and can be typed again', (tester, app) async {
    app.server.refuse(ApiEndpoints.resetPassword, 400, 'User.InvalidOtp');
    await ask(tester, app);

    await choose(tester, app);
    expect(find.text('الكود مش صح. راجع آخر رسالة وصلتك.'), findsOneWidget);

    app.server.recover(ApiEndpoints.resetPassword);
    await app.tap(tester, find.text('غيّر كلمة المرور'));
    expect(find.text('كلمة المرور اتغيّرت. سجّل دخولك بيها.'), findsOneWidget);
  });

  memberTest('the password everybody starts with is refused, and the member reads why', (tester, app) async {
    app.server.refuse(ApiEndpoints.resetPassword, 400, ApiException.sharedPasswordCode);
    await ask(tester, app);
    await choose(tester, app);

    expect(find.textContaining('بيبدأ بيها'), findsOneWidget);
    expect(find.byKey(const Key('reset_code')), findsOneWidget);
  });

  memberTest('a code cut short or a password under 8 letters is not sent', (tester, app) async {
    await ask(tester, app);

    await choose(tester, app, code: '123', password: 'short');

    expect(find.text('الكود 6 أرقام'), findsOneWidget);
    expect(find.text('8 حروف أو أرقام على الأقل'), findsOneWidget);
    expect(app.server.sent('POST', ApiEndpoints.resetPassword), isEmpty);
  });

  // The server takes 8 or more.
  memberTest('a password of exactly 8 is enough, one of 7 is not', (tester, app) async {
    await ask(tester, app);

    await choose(tester, app, password: 'secret7');
    expect(app.server.sent('POST', ApiEndpoints.resetPassword), isEmpty);

    await choose(tester, app, password: 'secret78');
    expect(app.server.sent('POST', ApiEndpoints.resetPassword), [
      {'email': 'member@test.local', 'code': '123456', 'newPassword': 'secret78'},
    ]);
  });

  memberTest('when the code could not be asked for, the member is told and is not asked for one', (tester, app) async {
    app.server.refuse(ApiEndpoints.forgotPassword, 500);

    await ask(tester, app);

    expect(find.text('تعذر إرسال الطلب، حاول مرة أخرى.'), findsOneWidget);
    expect(find.byKey(const Key('reset_code')), findsNothing);
  });

  memberTest('backing out sends nothing', (tester, app) async {
    await app.open(tester, signedIn: false);
    await app.tap(tester, find.text('نسيت كلمة المرور؟'));
    await app.tap(tester, find.text('إلغاء'));

    expect(app.server.sent('POST', ApiEndpoints.forgotPassword), isEmpty);
  });
}

/// The next one to sign in is Sara, a new member with no coach yet.
void _sarasTurn(GymServer server) {
  final sara = {
    ...member(),
    'id': 'user-2',
    'firstName': 'Sara',
    'gymMemberships': [
      {'gymId': 'gym-1', 'gymName': 'Test Gym', 'memberNumber': '100300', 'isActive': true},
    ],
  };
  server.replies['POST ${ApiEndpoints.login}'] = {...server.replies['POST ${ApiEndpoints.login}'] as Map, 'user': sara};
  server.answers[ApiEndpoints.profile] = sara;
}

/// What only Mona should read: her coach, sessions left, weight, notices.
const _monasOwn = ['Omar', '7 من 10', '77.5', 'تذكير بالحصة'];

const _screensOfHers = [
  AppRoutes.home,
  PlanRoutes.plan,
  AppRoutes.workoutHistory,
  AppRoutes.progress,
  AppRoutes.schedule,
  AppRoutes.bookSession,
  AppRoutes.chat,
  AppRoutes.notifications,
  AppRoutes.leaderboard,
  AppRoutes.checkin,
  AppRoutes.membership,
  AppRoutes.exerciseProgress,
];

/// Every text on [_screensOfHers].
Future<List<String>> _readAll(WidgetTester tester, MemberApp app) async {
  final read = <String>[];
  for (final path in _screensOfHers) {
    await app.go(tester, path);
    read.addAll(tester.widgetList<RichText>(find.byType(RichText)).map((t) => t.text.toPlainText()));
  }
  return read;
}

Future<void> _signOut(WidgetTester tester, MemberApp app) async {
  await app.go(tester, AppRoutes.settings);
  await app.tap(tester, find.text('تسجيل الخروج'));
  await app.tap(tester, find.text('خروج'));
}

/// One phone, two members: nothing of the first is left for the second.
void _nextMemberTests() {
  memberTest('goes back to the sign-in screen, and the next member sees only their own', (tester, app) async {
    await app.open(tester);
    expect(find.text('Mona'), findsOneWidget);
    await _signOut(tester, app);
    expect(app.at, AppRoutes.login);
    expect(find.byKey(const Key('signed_out_notice')), findsNothing, reason: 'the member did this themselves');

    _sarasTurn(app.server);
    app.server.refuse(ApiEndpoints.myPackages, 500);
    await _signIn(tester, app);

    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('باقي 7 من 10 حصص'), findsNothing, reason: 'that was the first member');
  });

  memberTest('leaves nothing of theirs for the next member on the phone, even when nothing loads for that one',
      (tester, app) async {
    await app.open(tester);
    final first = await _readAll(tester, app);
    expect([for (final of in _monasOwn) if (first.any((text) => text.contains(of))) of], _monasOwn);
    await _signOut(tester, app);

    _sarasTurn(app.server);
    app.server.breakDown();
    await _signIn(tester, app);
    final next = await _readAll(tester, app);

    expect([for (final text in next) if (_monasOwn.any(text.contains)) text], isEmpty);
  });

  memberTest('shows the next member no food or water of the last one while their own is loading', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.nutrition);
    expect(find.text('Ful medames'), findsOneWidget);
    await app.go(tester, AppRoutes.waterTracker);
    expect(find.text('1.5 لتر'), findsOneWidget);
    await _signOut(tester, app);

    expect([foodLogProvider, waterLogProvider, todaysWaterProvider].where(app.container.exists), isEmpty,
        reason: 'still on the phone with nobody signed in');

    _sarasTurn(app.server);
    for (final path in [ApiEndpoints.foodLog, ApiEndpoints.waterLog]) {
      addTearDown(app.server.hold('GET', path));
    }
    await _signIn(tester, app);
    await app.go(tester, AppRoutes.nutrition);
    expect(find.text('Ful medames'), findsNothing);
    await app.go(tester, AppRoutes.waterTracker);
    expect(find.text('1.5 لتر'), findsNothing);
  });
}

void _signOutTests() {
  memberTest('forgets the photos it showed: the next one\'s phone asks the server for them itself', (tester, app) async {
    const photo = 'api/v1/progress/photos/ph-1/file';
    app.server.answers[ApiEndpoints.progressPhotos] = [
      {...Samples.progressPhoto(), 'photoUrl': photo, 'thumbnailUrl': null},
    ];
    app.server.answers['/$photo'] = 'the picture';
    await app.open(tester);
    await app.go(tester, AppRoutes.progressPhotos);
    await app.go(tester, AppRoutes.home);
    await app.go(tester, AppRoutes.progressPhotos);
    expect(app.server.reads('/$photo'), 1, reason: 'kept while the member is signed in');

    await _signOut(tester, app);
    await _signIn(tester, app);
    await app.go(tester, AppRoutes.progressPhotos);

    expect(app.server.reads('/$photo'), 2);
  });

  memberTest('keeps nothing of the member on the phone itself', (tester, app) async {
    await app.open(tester);
    const kept = [StorageKeys.userBox, StorageKeys.gymBox, StorageKeys.planFeaturesBox];
    expect(Hive.box(StorageKeys.userBox).values, isNotEmpty);
    await _signOut(tester, app);

    for (final box in kept) {
      expect(Hive.box(box).values, isEmpty, reason: box);
    }
    expect(await app.storage.read(SecureStorageKey.accessToken), isNull);
  });

  memberTest('by the server says why the member is back on the sign-in screen', (tester, app) async {
    await app.open(tester);
    for (final path in [ApiEndpoints.myPackages, ApiEndpoints.refreshToken]) {
      app.server.refuse(path, 401, 'UNAUTHORIZED');
    }

    await app.leaveAndComeBack(tester);

    expect(app.at, AppRoutes.login);
    expect(find.text('تم تسجيل خروجك. سجّل دخولك تاني.'), findsOneWidget);
  });
}
