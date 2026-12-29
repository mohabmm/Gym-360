import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';

import '../../helpers/desk_server.dart';
import '../../integration/helpers/test_api_client.dart';

/// A coach recorded a session for the wrong person and it is no longer today. Nobody at the desk
/// could give it back unless the member himself said, in his app, that it was not his.
const _member = MemberId('m-1');
final _reverse = ApiEndpoints.sessionReverse('s-2');
final _confirm = find.byKey(const ValueKey('take-back-confirm'));

Map<String, dynamic> _session(String id, int day, {String confirmation = 'Confirmed', Map<String, dynamic>? takenBack}) => {
      'id': id,
      'gymId': 'gym-1',
      'trainerId': 't-1',
      'memberId': 'm-1',
      'scheduledAt': '2026-12-${day}T18:00:00.000Z',
      'durationMinutes': 60,
      'sessionType': 'PersonalTraining',
      'status': 'Completed',
      'createdAt': '2026-12-${day}T18:00:00.000Z',
      'memberConfirmation': confirmation,
      'packageId': 'p-1',
      'takenBack': takenBack,
    };

const _takenBack = {'at': '2020-12-29T12:00:00Z', 'byCoach': false, 'afterObjection': false, 'reason': 'اليوم غلط', 'byName': 'نهى سمير'};

/// A package of 10 the session was taken from.
Map<String, dynamic> _package({String status = 'Active', int left = 7}) => {
      'id': 'p-1',
      'memberId': 'm-1',
      'name': 'باقة الصيف',
      'totalSessions': 10,
      'remainingSessions': left,
      'cancelledSessions': status == 'Cancelled' ? 7 : 0,
      'status': status,
    };

DeskServer _server({List<Object> packages = const []}) => DeskServer()
  ..answersGet(ApiEndpoints.gymMemberById(kGym, _member),
      {'memberId': 'm-1', 'firstName': 'منى', 'lastName': 'علي', 'email': 'mona@gym.eg', 'role': 'trainee'})
  ..answersGet(ApiEndpoints.sessionPackages, packages)
  ..answersGet(ApiEndpoints.billingMemberPayments(_member), <Object>[])
  ..answersGet(ApiEndpoints.sessions, {
    'items': [_session('s-1', 10, confirmation: 'Reversed', takenBack: _takenBack), _session('s-2', 12)],
    'totalPages': 1,
  });

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.tap(what);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the desk takes back a session the member had confirmed, once it wrote why', (tester) async {
    final server = _server()..accepts(_reverse);
    await server.open(tester, const MemberDetailScreen(memberId: 'm-1'));
    await _tap(tester, find.byKey(const ValueKey('take-back-s-2')));
    expect(tester.widget<FilledButton>(_confirm).onPressed, isNull, reason: 'a reason is needed');

    await tester.enterText(find.byKey(const ValueKey('take-back-reason')), 'كانت لعضو تاني');
    await tester.pump();
    await _tap(tester, _confirm);

    expect(server.lastSent, {'reason': 'كانت لعضو تاني'});
    expect(_confirm, findsNothing);
    expect(find.text('الحصة اترجّعت ومابقتش محسوبة'), findsOneWidget);
  });

  for (final (what, package, says) in [
    ('how many are left now and after it', _package(), 'باقي دلوقتي 7 من 10، وهيبقى الباقي 8'),
    ('that nothing goes back to a package whose rest was cancelled', _package(status: 'Cancelled', left: 0), 'مفيش حصة هترجع لها'),
  ]) {
    testWidgets('the question says $what', (tester) async {
      await _server(packages: [package]).open(tester, const MemberDetailScreen(memberId: 'm-1'));
      await _tap(tester, find.byKey(const ValueKey('take-back-s-2')));

      expect(find.textContaining(says), findsOneWidget);
    });
  }

  testWidgets('the package card moves by itself once the session is off its count', (tester) async {
    final server = _server(packages: [_package()])..accepts(_reverse);
    await server.open(tester, const MemberDetailScreen(memberId: 'm-1'));
    await _tap(tester, find.byKey(const ValueKey('take-back-s-2')));
    await _tap(tester, find.text('اليوم غلط'));
    await _tap(tester, _confirm);
    expect(find.text('باقي 7 حصص من 10'), findsWidgets, reason: 'the server counts it a moment later');

    server.api.adapter.instead(ApiEndpoints.sessionPackages).get([_package(left: 8)]);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('باقي 8 حصص من 10'), findsWidgets);
  });

  for (final (role, sees) in [('receptionist', findsNothing), ('manager', findsOneWidget)]) {
    testWidgets('where the gym keeps it for the manager: the button for a $role', (tester) async {
      await _server().open(tester, const MemberDetailScreen(memberId: 'm-1'),
          flags: {FeatureFlagKeys.ptDeskCorrections: false}, role: role);
      expect(find.byKey(const ValueKey('take-back-s-2')), sees);
    });
  }
  _windowTests();
}

void _windowTests() {
  testWidgets('a usual reason is one tap; a refusal is said in the window, which stays', (tester) async {
    final server = _server()..refusesPost(_reverse, 409, 'Scheduling.SessionNotRecorded.Conflict');
    await server.open(tester, const MemberDetailScreen(memberId: 'm-1'));
    await _tap(tester, find.byKey(const ValueKey('take-back-s-2')));
    await _tap(tester, find.text('اليوم غلط'));
    await _tap(tester, _confirm);

    expect(server.lastSent, {'reason': 'اليوم غلط'});
    expect(find.text('الحصة دي رجعت للباقة قبل كده.'), findsOneWidget);
  });

  testWidgets('one already taken back says so and is not offered again; without the feature nothing shows', (tester) async {
    await _server().open(tester, const MemberDetailScreen(memberId: 'm-1'));
    expect(find.textContaining('اترجّعت · \u2068نهى سمير\u2069 · 29 ديسمبر'), findsOneWidget);
    expect(find.text('السبب: اليوم غلط'), findsOneWidget);
    expect(find.byKey(const ValueKey('take-back-s-1')), findsNothing);

    await _server().open(tester, const MemberDetailScreen(memberId: 'm-1'), flags: {FeatureFlagKeys.ptDualSessionLogging: false});
    expect(find.byKey(const ValueKey('member-sessions')), findsNothing);
  });
}
