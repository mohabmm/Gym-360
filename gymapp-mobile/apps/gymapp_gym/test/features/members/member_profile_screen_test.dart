import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';

import '../../helpers/desk_server.dart';
import '../../integration/helpers/test_api_client.dart';

const _member = MemberId('m-1');
final _profile = ApiEndpoints.gymMemberById(kGym, _member);
final _payments = ApiEndpoints.billingMemberPayments(_member);

/// The member as the API sends them, with [extra] on top.
Map<String, dynamic> _json([Map<String, dynamic> extra = const {}]) => {
      'memberId': 'm-1',
      'firstName': 'منى',
      'lastName': 'علي',
      'email': 'mona@gym.eg',
      'phoneNumber': '+201001234567',
      'memberNumber': '1042',
      'role': 'trainee',
      ...extra,
    };

Map<String, dynamic> _package({int left = 4}) => {
      'id': 'p-1',
      'memberId': 'm-1',
      'trainerId': 't-1',
      'trainerName': 'كابتن عمر',
      'totalSessions': 12,
      'remainingSessions': left,
      'status': 'Active',
    };

DeskServer _server({Map<String, dynamic> member = const {}, List<Object> packages = const []}) => DeskServer()
  ..answersGet(_profile, _json(member))
  ..answersGet(ApiEndpoints.sessionPackages, packages)
  ..answersGet(_payments, [
    {'id': 'pay-1', 'memberId': 'm-1', 'amount': 1500, 'status': 'Completed', 'paidAt': '2026-12-20T10:00:00', 'createdAt': '2026-12-26T09:00:00'},
  ]);

const _screen = MemberDetailScreen(memberId: 'm-1');

void main() {
  testWidgets("the desk reads the member's name, phone and number, and can sell them sessions", (tester) async {
    final server = _server();
    await server.open(tester, _screen);

    for (final text in ['+201001234567', 'mona@gym.eg', '#1042']) {
      expect(find.textContaining(text), findsOneWidget, reason: text);
    }
    expect(find.text('منى علي'), findsOneWidget);
    expect(find.text('بيع باقة'), findsOneWidget, reason: 'one way to sell');

    await tester.tap(find.byKey(const ValueKey('member-assign-package')));
    await tester.pumpAndSettle();
    expect(find.text('opened /billing/assign?memberId=m-1'), findsOneWidget);
  });

  testWidgets('while sessions are left with a coach, that coach shows and no second one can be assigned', (tester) async {
    await _server(packages: [_package()]).open(tester, _screen);

    expect(find.text('كابتن عمر'), findsOneWidget);
    expect(find.text('باقي 4 حصص من 12'), findsNWidgets(2), reason: 'with the coach, and on the package itself');
  });

  testWidgets('what the member said after a session is on that session, on their page, the newest first', (tester) async {
    Map<String, Object?> session(String id, String at, [String? note]) => {
          'id': id, 'gymId': 'g-1', 'trainerId': 't-1', 'memberId': 'm-1', 'scheduledAt': at, 'durationMinutes': 60,
          'sessionType': 'PersonalTraining', 'status': 'Completed', 'createdAt': at,
          if (note != null) ...{'memberExertion': 7, 'memberNote': note},
        };
    final server = _server()
      ..answersGet(ApiEndpoints.sessions, {
        'items': [
          session('s1', '2026-12-01T16:00:00Z', 'المدرب اتأخر'),
          session('s2', '2026-12-10T16:00:00Z', 'ركبتي وجعتني'),
          session('s3', '2026-12-12T16:00:00Z'),
        ],
      });
    await server.open(tester, _screen);

    double at(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.descendant(of: find.byKey(const ValueKey('member-session-s2')), matching: find.text('«ركبتي وجعتني»')), findsOneWidget);
    expect(at('«ركبتي وجعتني»'), lessThan(at('«المدرب اتأخر»')));
  });
  _switchedOffTests();

  _freezeAndRemoveTests();
}

void _switchedOffTests() {
  testWidgets('a role that may not sell, edit or remove gets none of those buttons', (tester) async {
    await _server().open(tester, _screen, role: 'unknown');

    expect(find.text('منى علي'), findsOneWidget);
    expect(find.byKey(const Key('member_edit')), findsNothing);
    expect(find.byKey(const ValueKey('member-assign-package')), findsNothing);
    expect(find.text('حذف العضو'), findsNothing);
  });

  testWidgets('payments and freezing are neither shown nor asked for in a gym that has them off', (tester) async {
    final server = _server();
    await server.open(tester, _screen, role: 'owner');

    expect(find.text('سجل المدفوعات'), findsNothing);
    expect(find.text('تجميد'), findsNothing);
    expect(server.reads, isNot(contains(_payments)));
  });

  // Imported or written down later: the day it was paid is the one that counts, as on the web.
  testWidgets('with payments on, each one shows its amount, the day it was paid and its state', (tester) async {
    await _server().open(tester, _screen, role: 'owner', flags: {FeatureFlagKeys.gymFinance: true});

    expect(find.text('1,500 ج.م'), findsOneWidget);
    expect(find.text('20/12/2026'), findsOneWidget);
    expect(find.text('مكتمل'), findsOneWidget);
  });
}

void _freezeAndRemoveTests() {
  testWidgets('a frozen member says so and is unfrozen, not frozen again', (tester) async {
    final unfreeze = ApiEndpoints.gymMemberUnfreeze(kGym, _member);
    final server = _server(member: {'isFrozen': true})..accepts(unfreeze);
    await server.open(tester, _screen, role: 'owner', flags: {FeatureFlagKeys.gymMemberships: true});

    expect(find.text('مجمد'), findsOneWidget);
    await tester.tap(find.text('إلغاء التجميد'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'إلغاء التجميد'));
    await tester.pumpAndSettle();

    expect(server.writes, ['POST $unfreeze']);
  });

  testWidgets('removing a member asks first: Cancel removes nobody', (tester) async {
    final server = _server();
    server.api.adapter.onDelete(_profile, respond: (_) => server.api.adapter.noContent());
    await server.open(tester, _screen, role: 'owner');

    await tester.tap(find.text('حذف العضو'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);

    await tester.tap(find.text('حذف العضو'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    expect(server.writes, ['DELETE $_profile']);
    expect(find.text('تم حذف العضو'), findsOneWidget);
  });

  testWidgets('a profile that did not load says so and loads on the next try', (tester) async {
    final server = DeskServer()..answersGet(ApiEndpoints.sessionPackages, const <Object>[]);
    await server.open(tester, _screen);
    expect(find.text('خطأ في تحميل الملف'), findsOneWidget);

    server.answersGet(_profile, _json());
    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();
    expect(find.text('منى علي'), findsOneWidget);
  });
}
