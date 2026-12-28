import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

/// The answer to a sign-in: staff of [gymId], or of no gym yet.
Json _login({String role = 'staff', String? gymId = kGymId, String id = 'u-1'}) => {
      'accessToken': 'fresh',
      'refreshToken': 'fresh-refresh',
      'expiresAt': '2027-12-28T00:00:00Z',
      'user': {'id': id, 'email': 'heba@gym.eg', 'firstName': 'هبة', 'lastName': 'سمير', 'role': role, 'gymId': gymId},
    };

extension on DeskApp {
  void answersLogin(Json answer) =>
      server.api.adapter.onPost(ApiEndpoints.login, respond: (_) => server.api.adapter.ok(answer));

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'heba@gym.eg');
    await tester.enterText(find.byType(TextFormField).at(1), 'Secret 1');
    await tap(find.text('تسجيل الدخول'));
  }

  /// Settings, then sign out and [answer] the question.
  Future<void> signOut({String answer = 'خروج'}) async {
    await go(RoutePaths.gymProfile);
    await tapText('تسجيل الخروج');
    await tapText(answer);
  }
}

void main() {
  useDeskPhone();
  _signInTests();
  _refusedTests();
  _ownerTests();
  _signOutTests();
  _sessionEndTests();
  _suspendedTests();
  _gymTests();
}

void _signInTests() {
  testWidgets('a signed-out desk sees only the login; signing in opens the home of their gym and is remembered', (tester) async {
    final app = DeskApp(tester)
      ..signedIn = false
      ..answersLogin(_login());
    await app.open(RoutePaths.members);
    expect(app.address, RoutePaths.login, reason: 'a typed address does not get in');
    app.server.api.adapter.recorded.clear();

    await app.signIn(tester);

    expect(app.address, RoutePaths.dashboard);
    final storage = app.server.api.storage;
    expect(await storage.getAccessToken(), 'fresh');
    expect(await storage.getRefreshToken(), 'fresh-refresh');
    expect(await storage.getUserId(), 'u-1');
    expect(await storage.getCurrentGymId(), kGymId);
    expect(await storage.getUserRole(), 'receptionist', reason: 'a tier the token does not name is the least one');
    expect(app.server.reads, contains(ApiEndpoints.featureFlagsMe), reason: "this gym's own switches are asked for");
    await app.close();
  });

  testWidgets('a desk signed in before opens without a password, also with the server down', (tester) async {
    final first = DeskApp(tester)
      ..signedIn = false
      ..answersLogin(_login());
    await first.open();
    await first.signIn(tester);
    await first.close();

    final later = DeskApp(tester)..server.refusesGet(ApiEndpoints.profile, 503, 'DOWN');
    await later.open();

    expect(later.address, RoutePaths.dashboard);
    expect(later.state.read(authProvider).value?.user?.firstName, 'هبة');
    await later.close();
  });
}

/// An owner whose login names [gyms] of theirs but opens none yet.
Json _ownerLogin(List<Json> gyms) {
  final answer = _login(role: 'owner', gymId: null);
  return {...answer, 'user': {...answer['user']! as Map, 'ownedGyms': gyms}};
}

void _refusedTests() {
  // A stopped account read «ليس لديك صلاحية…», and nobody knew what to do about it.
  for (final (status, code, said) in const [
    (403, 'User.AccountSuspended', 'الحساب ده موقوف. كلّم مدير الجيم أو الدعم.'),
    (403, 'User.AccountDeleted', 'الحساب ده اتمسح. كلّم مدير الجيم أو الدعم.'),
    (500, 'X', 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'),
  ]) {
    testWidgets('a sign-in refused with $code says why, and the button works again', (tester) async {
      final app = DeskApp(tester)..signedIn = false;
      app.server.refusesPost(ApiEndpoints.login, status, code);
      await app.open();
      await app.signIn(tester);
      expect(find.text(said), findsOneWidget);
      expect(app.enabled(find.byType(AppButton)), isTrue);
      await app.close();
    });
  }
}

void _ownerTests() {
  testWidgets('an owner whose gym did not open stays signed out, is told, and gets in on the next try', (tester) async {
    final app = DeskApp(tester, role: 'owner')
      ..signedIn = false
      ..answersLogin(_ownerLogin([{'gymId': kGymId, 'name': 'جيم التجمع'}]));
    final api = app.server.api.adapter;
    api.instead(ApiEndpoints.selectGym).postWith((_) => api.error(500, code: 'REFUSED'));
    await app.open();
    await app.signIn(tester);
    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsOneWidget);
    expect(await app.server.api.storage.getAccessToken(), isNull, reason: 'a login for no gym is not kept');

    api.instead(ApiEndpoints.selectGym).post({..._login(role: 'owner'), 'accessToken': 'for-the-gym'});
    final post = app.hold();
    await app.tap(find.text('تسجيل الدخول'));
    expect(find.text('حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.'), findsNothing, reason: 'the old answer is gone while it tries');
    post.release();
    await tester.pumpAndSettle();
    expect(app.address, RoutePaths.dashboard);
    expect(await app.server.api.storage.getAccessToken(), 'for-the-gym');
    expect(await app.server.api.storage.getUserRole(), 'owner');
    await app.close();
  });

  testWidgets('the eye shows the password and hides it again', (tester) async {
    final app = DeskApp(tester)..signedIn = false;
    await app.open();
    bool hidden() => tester.widget<EditableText>(find.byType(EditableText).at(1)).obscureText;
    expect(hidden(), isTrue);
    final eye = find.descendant(of: find.byType(TextFormField).at(1), matching: find.byType(IconButton));
    await app.tap(eye);
    expect(hidden(), isFalse);
    await app.tap(eye);
    expect(hidden(), isTrue);
    await app.close();
  });
}

void _signOutTests() {
  testWidgets('signing out asks first; "cancel" stays signed in', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    await app.signOut(answer: 'إلغاء');

    expect(app.address, RoutePaths.gymProfile);
    expect(await app.server.api.storage.getAccessToken(), isNotNull);
    await app.close();
  });

  testWidgets('signing out shows the login and leaves nothing of the gym on the phone', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    await app.signOut();

    expect(app.address, RoutePaths.login);
    expect(await app.server.api.storage.getAccessToken(), isNull);
    for (final box in [StorageKeys.userBox, StorageKeys.gymBox, StorageKeys.planFeaturesBox, HiveFeatureFlagCache.boxName]) {
      expect(Hive.box<dynamic>(box).isEmpty, isTrue, reason: box);
    }
    expect(find.text('محتاجين تدخل تاني'), findsNothing, reason: 'they chose to leave');
    await app.close();
  });
}

void _sessionEndTests() {
  /// The server ends the session while the desk is on the members list.
  Future<DeskApp> endedBy401(WidgetTester tester) async {
    final app = DeskApp(tester);
    await app.open();
    final api = app.server.api.adapter;
    api.onPost(ApiEndpoints.refreshToken, respond: (_) => api.error(401, code: 'INVALID_REFRESH_TOKEN'));
    api.instead(ApiEndpoints.gymMembers(kGym)).refuseGet(401, 'UNAUTHORIZED');
    await app.go(RoutePaths.members);
    return app;
  }

  testWidgets('a session the server ended goes to the login and says why', (tester) async {
    final app = await endedBy401(tester);

    expect(app.address, RoutePaths.login);
    expect(find.text('محتاجين تدخل تاني'), findsOneWidget);
    expect(find.text('الدخول المحفوظ انتهى أو اتلغى من السيرفر.'), findsOneWidget);
    await app.close();
  });

  // The phone kept the first gym's name, phone and address and showed them to the next
  // gym's staff until they signed out themselves.
  testWidgets('the next person, of another gym, does not see the first gym', (tester) async {
    const other = 'gym-2';
    final app = await endedBy401(tester);
    app
      ..answersLogin(_login(gymId: other))
      ..server.answersGet(ApiEndpoints.gymById(const GymId(other)), {...gymJson(GymWords.arabic), 'id': other, 'name': 'جيم المعادي'});
    await app.signIn(tester);
    await app.go(RoutePaths.gymProfile);

    expect(find.text('جيم المعادي'), findsOneWidget);
    expect(find.text('جيم التجمع'), findsNothing);
    await app.close();
  });
}

void _suspendedTests() {
  // The next gym was shown as stopped until the app was closed.
  testWidgets('signing out of a suspended gym and into another: the other one is not shown as suspended', (tester) async {
    final app = DeskApp(tester)..answersLogin(_login(gymId: 'gym-2'));
    await app.open();
    app.pushes.suspend(true);
    await tester.pumpAndSettle();
    expect(find.byType(GymSuspensionOverlay), findsOneWidget);
    await app.go(RoutePaths.gymProfile);
    unawaited(app.state.read(authProvider.notifier).logout());
    await tester.pumpAndSettle();
    await app.signIn(tester);

    expect(app.address, RoutePaths.dashboard);
    expect(find.byType(GymSuspensionOverlay), findsNothing);
    await app.close();
  });
}

void _gymTests() {
  // It was read once and kept until sign-out: a new phone number or name set on the web
  // never reached the desk.
  testWidgets("the gym's page shows the gym as it is now, and the kept copy only with no network", (tester) async {
    final first = DeskApp(tester);
    await first.open(RoutePaths.gymProfile);
    expect(find.text('جيم التجمع'), findsOneWidget);
    expect(find.text('كلام مكتوب, القاهرة'), findsOneWidget);
    await first.close();

    final renamed = DeskApp(tester)..server.answersGet(ApiEndpoints.gymById(kGym), {...gymJson(GymWords.arabic), 'name': 'جيم النادي'});
    await renamed.open(RoutePaths.gymProfile);
    expect(find.text('جيم النادي'), findsOneWidget);
    await renamed.close();

    final offline = DeskApp(tester)..server.refusesGet(ApiEndpoints.gymById(kGym), 503, 'DOWN');
    await offline.open(RoutePaths.gymProfile);
    expect(find.text('جيم النادي'), findsOneWidget);
    expect(find.text('+20221234567'), findsOneWidget);
    await offline.close();
  });

  testWidgets('an account of no gym is told what to do, and can sign out', (tester) async {
    final app = DeskApp(tester);
    app.server
      ..answersGet(ApiEndpoints.profile, {'id': kDeskId, 'email': 'd@gym.eg', 'firstName': 'هبة', 'lastName': 'سمير', 'role': 'GymStaff'});
    await app.server.api.storage.deleteKey(SecureStorageKey.currentGymId);
    await app.open();

    expect(find.text('هذا الحساب غير مرتبط بصالة'), findsOneWidget);
    expect(app.server.reads.where((path) => path.contains('/gyms/')), isEmpty);
    await app.tapText('الإعدادات');
    await app.tapText('تسجيل الخروج');
    await app.tapText('خروج');
    expect(app.address, RoutePaths.login);
    await app.close();
  });

  testWidgets('a phone that lost its gym takes the active one from the profile', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(ApiEndpoints.profile, {
      'id': kDeskId,
      'email': 'd@gym.eg',
      'firstName': 'هبة',
      'lastName': 'سمير',
      'role': 'GymStaff',
      'gymMemberships': [
        {'gymId': 'gym-old', 'isActive': false},
        {'gymId': kGymId, 'isActive': true},
      ],
    });
    await app.server.api.storage.deleteKey(SecureStorageKey.currentGymId);
    await app.open();

    expect(app.state.read(currentGymIdProvider), kGymId);
    expect(await app.server.api.storage.getCurrentGymId(), kGymId);
    await app.close();
  });
}
