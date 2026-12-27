import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/consent_screen.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/link_gym_screen.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/profile_setup_screen.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/register_screen.dart';

import '../../helpers/member_screen.dart';
import '../../integration/helpers/sample_payloads.dart';
import '../../phone/phone_harness.dart';

void main() {
  group('signing up', _signUpTests);
  group('setting up the profile', _profileTests);
  group('linking the gym', _linkTests);
}

/// Notes who signed in and what their profile became, without the phone's storage.
class _NewMember extends SignedInMember {
  AuthResponse? signedInWith;
  UserModel? profile;

  @override
  Future<void> login(AuthResponse response) async => signedInWith = response;
  @override
  Future<void> updateUser(UserModel user) async => profile = user;
}

// ── Signing up ──────────────────────────────────────────────────────────────────────────────

const _form = {
  'الاسم الأول': 'منى',
  'اسم العائلة': 'علي',
  'البريد الإلكتروني': 'mona@test.local',
  'كلمة المرور': 'P@ssw0rd12',
  'تأكيد كلمة المرور': 'P@ssw0rd12',
};

typedef _SignUp = ({MemberScreen app, _NewMember member});

Future<_SignUp> _openSignUp(WidgetTester tester, {String? refusal}) async {
  final app = MemberScreen();
  final member = _NewMember();
  app.server.onPost(ApiEndpoints.register,
      respond: (_) => refusal == null
          ? app.server.created({...Samples.authResponse(), 'user': {...Samples.user(), 'role': 'Trainee'}})
          : app.server.error(400, code: refusal, message: 'A sentence in English.'));
  await app.open(tester, const RegisterScreen(),
      overrides: [authProvider.overrideWith(() => member)],
      next: {AppRoutes.consent: const ConsentScreen(), AppRoutes.register: const RegisterScreen()});
  return (app: app, member: member);
}

/// Fills the form with [_form] and [more], and goes on to the consent page.
Future<void> _fillAndGoOn(WidgetTester tester, [Map<String, String> more = const {}]) async {
  await fillFields(tester, {..._form, ...more});
  await tapAndSettle(tester, find.text('التالي'));
}

/// Agrees to the required consent and creates the account.
Future<void> _agreeAndCreate(WidgetTester tester) async {
  await tapAndSettle(tester, find.byType(Checkbox).first);
  await tapAndSettle(tester, find.text('إنشاء الحساب'));
}

void _signUpTests() {
  const phoneField = 'رقم الهاتف (اختياري)';

  testWidgets('a form with mistakes stays open and says what to fix', (tester) async {
    await _openSignUp(tester);
    await fillFields(tester, {..._form, 'الاسم الأول': ' ', 'كلمة المرور': 'short', 'البريد الإلكتروني': 'mona'});
    await tapAndSettle(tester, find.text('التالي'));

    for (final mistake in [
      'الاسم الأول مطلوب',
      'بريد إلكتروني غير صالح',
      'كلمة المرور يجب أن تكون 8 أحرف على الأقل',
      'كلمات المرور غير متطابقة',
    ]) {
      expect(find.text(mistake), findsOneWidget, reason: mistake);
    }
    expect(find.byType(ConsentScreen), findsNothing);
  });

  testWidgets('no account is made before the member agrees; then it is sent as a member and signs in', (tester) async {
    final (:app, :member) = await _openSignUp(tester);
    await _fillAndGoOn(tester, {phoneField: ' 01128506941 '});
    await tapAndSettle(tester, find.text('إنشاء الحساب'));
    expect(app.sent('POST', ApiEndpoints.register), isEmpty);

    await _agreeAndCreate(tester);
    expect(app.sent('POST', ApiEndpoints.register), [
      {
        'email': 'mona@test.local',
        'password': 'P@ssw0rd12',
        'firstName': 'منى',
        'lastName': 'علي',
        'phone': '01128506941',
        'role': 'Trainee',
        'dataProcessingConsent': true,
        'marketingConsent': false,
      },
    ]);
    expect(member.signedInWith?.accessToken, 'new-access-token');
    expect(MemberScreen.wentTo(AppRoutes.profileSetup), findsOneWidget);
  });

  testWidgets('a phone number taken out again is not sent', (tester) async {
    final (:app, member: _) = await _openSignUp(tester);
    await _fillAndGoOn(tester, {phoneField: '01128506941'});
    await tapAndSettle(tester, find.byIcon(Icons.arrow_back));
    await _fillAndGoOn(tester);
    await _agreeAndCreate(tester);

    expect((app.sent('POST', ApiEndpoints.register).single as Map)['phone'], '');
  });

  for (final (code, told) in const [
    ('User.EmailAlreadyExists', 'الإيميل ده متسجّل قبل كده. سجّل دخولك أو استخدم إيميل تاني.'),
    ('User.InvalidPhoneNumber', 'رقم الموبايل مش مكتوب صح.'),
    ('ANYTHING_ELSE', failedAr),
  ]) {
    testWidgets('an account refused for $code says why in Arabic and signs nobody in', (tester) async {
      final (app: _, :member) = await _openSignUp(tester, refusal: code);
      await _fillAndGoOn(tester);
      await _agreeAndCreate(tester);

      expect(find.text(told), findsOneWidget);
      expect(member.signedInWith, isNull);
    });
  }
}

// ── Setting up the profile ──────────────────────────────────────────────────────────────────

Future<_SignUp> _openProfile(WidgetTester tester, {bool refuses = false}) async {
  final app = MemberScreen();
  final member = _NewMember();
  app.server
    ..onPut(ApiEndpoints.profile, respond: (_) => refuses ? app.server.error(500) : app.server.ok(null))
    ..onGet(ApiEndpoints.profile, respond: (_) => app.server.ok({...Samples.user(), 'gender': 'Female'}));
  await app.open(tester, const ProfileSetupScreen(), overrides: [authProvider.overrideWith(() => member)]);
  await tapAndSettle(tester, find.text('أنثى'));
  await tapAndSettle(tester, find.text('اختر التاريخ'));
  await tapAndSettle(tester, find.text('حسنًا'));
  await tapAndSettle(tester, find.text('حفظ والمتابعة'));
  return (app: app, member: member);
}

void _profileTests() {
  testWidgets('sends the gender and the birth date, and keeps the profile the server gives back', (tester) async {
    final (:app, :member) = await _openProfile(tester);

    final born = DateTime.now().subtract(const Duration(days: 7300)).toIso8601String().split('T').first;
    expect(app.sent('PUT', ApiEndpoints.profile), [
      {'dateOfBirth': born, 'gender': 'female'},
    ]);
    expect(member.profile?.gender, 'Female');
    expect(MemberScreen.wentTo(AppRoutes.linkGym), findsOneWidget);
  });

  // The server's profile has no height, weight or fitness level: what was typed there was lost.
  testWidgets('asks only for what the server keeps', (tester) async {
    await MemberScreen().open(tester, const ProfileSetupScreen());

    for (final lost in ['الطول (سم)', 'الوزن (كجم)', 'مستوى اللياقة']) {
      expect(find.text(lost), findsNothing, reason: lost);
    }
  });

  testWidgets('a profile that was not saved says so and does not go on', (tester) async {
    final (app: _, :member) = await _openProfile(tester, refuses: true);

    expect(find.text(failedAr), findsOneWidget);
    expect(member.profile, isNull);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });
}

// ── Linking the gym ─────────────────────────────────────────────────────────────────────────

Future<MemberScreen> _link(WidgetTester tester, String code, {String refusal = 'Gyms.GymCodeNotFound'}) async {
  final app = MemberScreen();
  app.server.onPost(ApiEndpoints.linkGym,
      respond: (_) => app.server.error(400, code: refusal, message: 'A sentence in English.'));
  await app.open(tester, const LinkGymScreen());
  await tester.enterText(find.byType(TextField), code);
  await tapAndSettle(tester, find.widgetWithText(AppButton, 'ربط الصالة'));
  return app;
}

void _linkTests() {
  testWidgets('a code that is too short is not sent, and the member is told how long it is', (tester) async {
    final app = await _link(tester, 'ABC');

    expect(app.sent('POST', ApiEndpoints.linkGym), isEmpty);
    expect(find.text('الكود لازم يكون 6 حروف أو أرقام'), findsOneWidget);
  });

  // The server never lets a member join by code: reception adds them, with a member number.
  for (final (refusal, told) in const [
    ('Gyms.GymCodeNotFound', 'مفيش جيم بالكود ده. راجع الكود مع الاستقبال.'),
    ('User.TraineeMustUseStaffCreate', 'الاستقبال هو اللي بيضيفك للجيم. اطلب منهم يسجّلوك بنفس الإيميل.'),
  ]) {
    testWidgets('a code refused for $refusal says what to do in Arabic', (tester) async {
      final app = await _link(tester, 'ABC123', refusal: refusal);

      expect((app.sent('POST', ApiEndpoints.linkGym).single as Map)['gymCode'], 'ABC123');
      expect(find.text(told), findsOneWidget);
    });
  }

  testWidgets('does not offer a QR scan the server cannot read', (tester) async {
    await MemberScreen().open(tester, const LinkGymScreen());

    expect(find.text('مسح QR'), findsNothing);
  });
}
