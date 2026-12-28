import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/staff_passwords.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/staff_list_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/trainer_detail_screen.dart';

import '../helpers/desk_jobs.dart' show settle;
import '../helpers/desk_server.dart';
import '../helpers/held_answers.dart';
import '../integration/helpers/test_api_client.dart';

/// The first password was lost, or the member came from the gym's old list: the desk gives a new
/// one from the person's page.
final _give = ApiEndpoints.identityFirstPassword(const UserId('p-1'));
final _roster = ApiEndpoints.gymTrainers(kGym);

const _button = ValueKey('give-first-password');
const _confirm = ValueKey('give-first-password-confirm');
const _email = ValueKey('give-first-password-email');
const _login = ValueKey('first-login-dialog');

Map<String, dynamic> _person({String email = 'mona@gym.eg'}) => {
      'memberId': 'p-1',
      'trainerId': 'p-1',
      'firstName': 'منى',
      'lastName': 'علي',
      'email': email,
      'phoneNumber': '+201001234567',
      'role': 'trainee',
    };

/// [refusal]: the code the API refuses the new password with.
DeskServer _server({String email = 'mona@gym.eg', String? refusal}) {
  final desk = DeskServer()
    ..answersGet(ApiEndpoints.gymMemberById(kGym, const MemberId('p-1')), _person(email: email))
    ..answersGet(ApiEndpoints.sessionPackages, const <Object>[])
    ..answersGet(_roster, [_person(email: email)]);
  if (refusal != null) return desk..refusesPost(_give, 400, refusal);
  final adapter = desk.api.adapter;
  adapter.onPost(_give, respond: (sent) => adapter.ok({'userId': 'p-1', 'email': sent.bodyAsMap?['email'] ?? email, 'initialPassword': 'new-pass'}));
  return desk;
}

const _memberPage = MemberDetailScreen(memberId: 'p-1');
const _coachPage = TrainerDetailScreen(trainerId: 'p-1');

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

/// What the Copy button puts on the clipboard.
Future<String> _copied(WidgetTester tester) async {
  String? text;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') text = (call.arguments as Map)['text'] as String?;
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  await _tap(tester, const ValueKey('first-login-copy'));
  return text!;
}

void main() {
  for (final MapEntry(key: who, value: (page, app)) in {
    'a member': (_memberPage, 'member/'),
    'a coach': (_coachPage, 'trainer/'),
  }.entries) {
    testWidgets('$who who cannot sign in gets a new password, after the desk confirms', (tester) async {
      final server = _server();
      await server.open(tester, page);

      await _tap(tester, _button);
      expect(find.textContaining('كلمة المرور القديمة هتقف'), findsOneWidget);
      expect(server.writes, isEmpty);
      await _tap(tester, _confirm);

      expect(server.writes, ['POST $_give']);
      expect(server.lastSent, isEmpty);
      final window = find.byKey(_login);
      for (final text in ['كلمة مرور جديدة', 'منى علي', 'mona@gym.eg', 'كلمة المرور: new-pass', 'انسخها أو ابعتها دلوقتي. لو ضاعت، اعمل واحدة جديدة من صفحته.']) {
        expect(find.descendant(of: window, matching: find.text(text)), findsOneWidget, reason: text);
      }
      expect(await _copied(tester), contains('Gym-360/$app'), reason: 'the app they sign in to');
    });
  }

  group('for a colleague', _colleagueTests);
  group('before it is given', _askingTests);
  group('a slow answer', _slowAnswerTests);

  for (final page in [_memberPage, _coachPage]) {
    testWidgets('someone who may not add people gets no button on ${page.runtimeType}', (tester) async {
      await _server().open(tester, page, role: 'unknown');
      expect(find.text('منى علي'), findsOneWidget);
      expect(find.byKey(_button), findsNothing);
    });
  }
}

/// The gym's staff list, as the server sends it: `id` is the line, `userId` the account.
DeskServer _staffServer() {
  Map<String, dynamic> line(String userId, String role, String name) =>
      {'id': 'line-$userId', 'gymId': kGymId, 'userId': userId, 'role': role, 'firstName': name, 'lastName': 'سمير', 'email': '$userId@gym.eg'};
  return _server()
    ..answersGet(ApiEndpoints.gymStaff(kGym), [line('boss', 'Owner', 'أحمد'), line('p-1', 'Receptionist', 'نور'), line('m-1', 'Manager', 'هبة')]);
}

void _colleagueTests() {
  testWidgets('a manager gives the receptionist who forgot theirs a new one, on the account and not on the list line', (tester) async {
    final server = _staffServer();
    await server.open(tester, const StaffListScreen(), role: 'manager');

    expect(find.byKey(_button), findsOneWidget, reason: 'only reception is below a manager');
    await _tap(tester, _button);
    expect(find.text('كلمة مرور جديدة لـ نور سمير؟'), findsOneWidget);
    await _tap(tester, _confirm);

    expect(server.writes, ['POST $_give']);
    expect(find.descendant(of: find.byKey(_login), matching: find.textContaining('المالك يقدر يعمل واحدة جديدة')), findsOneWidget);
    expect(await _copied(tester), contains('Gym-360/staff/'));
  });

  test('the owner helps all the staff, a manager the receptionists, nobody themselves', () {
    bool helps(String role, String colleague, {String userId = 'other'}) =>
        mayGiveStaffPassword((userId: 'me', role: role), StaffModel(id: 'l', userId: userId, gymId: kGymId, name: 'x', staffRole: colleague));

    expect(['owner', 'manager', 'receptionist'].map((job) => helps('owner', job)), everyElement(isTrue));
    expect(['owner', 'manager', 'receptionist'].map((job) => helps('manager', job)), [false, false, true]);
    expect(helps('receptionist', 'receptionist'), isFalse);
    expect(helps('owner', 'manager', userId: 'me'), isFalse);
  });
}

void _askingTests() {
  testWidgets('Cancel changes nothing', (tester) async {
    final server = _server();
    await server.open(tester, _memberPage);

    await _tap(tester, _button);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();

    expect(server.writes, isEmpty);
  });

  testWidgets('a member from the old list with no email: asked for one, and it is what they sign in with', (tester) async {
    final server = _server(email: 'imported-0007-abc@gymapp.local');
    await server.open(tester, _memberPage);
    await _tap(tester, _button);

    await _tap(tester, _confirm);
    expect(server.writes, isEmpty, reason: 'nobody can sign in without an email');

    await tester.enterText(find.byKey(_email), ' mona@mail.eg ');
    await _tap(tester, _confirm);
    expect(server.lastSent, {'email': 'mona@mail.eg'});
    expect(find.descendant(of: find.byKey(_login), matching: find.text('mona@mail.eg')), findsOneWidget);
  });

  testWidgets('a refusal says why and shows no login details', (tester) async {
    final server = _server(email: 'imported-0007-abc@gymapp.local', refusal: 'User.EmailAlreadyExists');
    await server.open(tester, _memberPage);
    await _tap(tester, _button);
    await tester.enterText(find.byKey(_email), 'taken@mail.eg');
    await _tap(tester, _confirm);

    expect(find.byKey(_login), findsNothing);
    expect(find.text('الإيميل ده متسجل قبل كده باسم حد تاني. استخدم إيميل مختلف.'), findsOneWidget);
  });
}

/// The desk asked for a new password, and the server has not answered yet.
Future<HeldAnswers> _askAndWait(WidgetTester tester, DeskServer server) async {
  await server.open(tester, _memberPage);
  final held = holdAnswers(server.api);
  await _tap(tester, _button);
  await tester.tap(find.byKey(_confirm));
  await settle(tester);
  return held;
}

void _slowAnswerTests() {
  testWidgets('while the answer is on its way a second tap asks for nothing', (tester) async {
    final server = _server();
    final held = await _askAndWait(tester, server);

    await tester.tap(find.byKey(_button), warnIfMissed: false);
    await settle(tester);
    expect(find.byKey(_confirm), findsNothing);

    held.release();
    await settle(tester);
    expect(server.writes, hasLength(1));
    expect(find.byKey(_login), findsOneWidget);
  });

  // The old password is gone by then: losing the new one too would lock them out.
  testWidgets('the desk left the page before the answer: the new password still shows', (tester) async {
    final server = _server();
    final held = await _askAndWait(tester, server);
    GoRouter.of(tester.element(find.byKey(_button))).go('/elsewhere');
    await settle(tester);
    expect(find.byKey(_button), findsNothing);

    held.release();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.descendant(of: find.byKey(_login), matching: find.text('كلمة المرور: new-pass')), findsOneWidget);
  });
}
