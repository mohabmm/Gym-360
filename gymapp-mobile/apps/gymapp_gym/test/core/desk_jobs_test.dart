import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/announcements/presentation/screens/create_announcement_screen.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/assign_package_screen.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/record_payment_screen.dart';
import 'package:gymapp_gym/features/classes/presentation/screens/class_detail_screen.dart';
import 'package:gymapp_gym/features/classes/presentation/screens/create_class_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/edit_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/add_staff_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/add_trainer_screen.dart';

import '../helpers/desk_fixtures.dart';
import '../helpers/desk_jobs.dart';
import '../helpers/held_answers.dart';
import '../integration/helpers/test_api_client.dart';

final _coachName = '${longCoach.firstName} ${longCoach.lastName}';
final _memberPage = '/members/${longMember.id}';
final _memberProfile = MemberDetailScreen(memberId: longMember.id);

Finder _button(String text) => find.widgetWithText(TextButton, text);

Future<void> _send(WidgetTester tester) => tapAndSettle(tester, find.byType(AppButton));

Future<void> _pickCoach(WidgetTester tester, Finder dropdown) async {
  await tapAndSettle(tester, dropdown);
  await tapAndSettle(tester, find.text(_coachName).last);
}

Future<void> _addMember(WidgetTester tester) async {
  await _sendNewMember(tester);
  await tapAndSettle(tester, find.byKey(const ValueKey('first-login-done')));
}

/// Fills in the member, their coach and 8 sessions, and sends them.
Future<void> _sendNewMember(WidgetTester tester) async {
  await fillForm(tester, ['Mona', 'Ali', '01012345678', 'mona@mail.eg']);
  await _pickCoach(tester, find.byKey(const ValueKey('assign-trainer')));
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '8');
  await tester.enterText(find.byKey(const ValueKey('assign-price')), '900');
  await _send(tester);
}

/// Sells 8 sessions for 900, a number and price that are not in the gym's list.
Future<void> _sellSessions(WidgetTester tester) async {
  await _pickCoach(tester, find.byKey(const ValueKey('trainer-dropdown')));
  await tapAndSettle(tester, find.byKey(const ValueKey('sell-another-size')));
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '8');
  await tester.enterText(find.byKey(const ValueKey('assign-price')), '900');
  await settle(tester);
  await tapAndSettle(tester, find.byKey(const ValueKey('assign-package')));
  await tapAndSettle(tester, find.text('Confirm'));
}

Future<void> _addStaff(WidgetTester tester) async {
  await fillForm(tester, ['Mona', 'Ali', 'mona@mail.eg', '01012345678']);
  await _send(tester);
  await tapAndSettle(tester, find.text('Done'));
}

Future<void> _addTrainer(WidgetTester tester) async {
  await fillForm(tester, ['Omar', 'Ali', '01012345678', 'omar@mail.eg']);
  await _send(tester);
  await tapAndSettle(tester, find.text('Done'));
}

Future<void> _recordPayment(WidgetTester tester) async {
  await tester.enterText(find.byKey(const ValueKey('member-search')), 'mona');
  await settle(tester);
  await tapAndSettle(tester, find.text('${shortMember.firstName} ${shortMember.lastName}'));
  await tester.enterText(find.byType(TextFormField), '500');
  await _send(tester);
}

Future<void> _createClass(WidgetTester tester) async {
  await fillForm(tester, ['Yoga']);
  await _pickCoach(tester, find.byType(DropdownButtonFormField<String>));
  await _send(tester);
}

Future<void> _createAnnouncement(WidgetTester tester) async {
  await fillForm(tester, ['Closed on Friday', 'The gym is closed this Friday.']);
  await _send(tester);
}

/// A red action on a page, then its confirm button.
Future<void> Function(WidgetTester) _confirmed(String action, String confirm) => (tester) async {
      await tapAndSettle(tester, find.text(action));
      await tapAndSettle(tester, _button(confirm).last);
    };

final _edit = DeskJob(path: '$_memberPage/edit', parent: _memberPage, screen: EditMemberScreen(memberId: longMember.id), save: _send);
final _remove = DeskJob(path: _memberPage, parent: RoutePaths.members, screen: _memberProfile, save: _confirmed('Remove Member', 'Remove'));
final _freeze = DeskJob(path: _memberPage, parent: RoutePaths.members, screen: _memberProfile, save: _confirmed('Freeze', 'Freeze'));
final _sale = DeskJob(
    path: RoutePaths.assignPackage, parent: RoutePaths.dashboard, screen: AssignPackageScreen(initialMemberId: longMember.id), save: _sellSessions);
const _payment = DeskJob(path: RoutePaths.recordPayment, parent: RoutePaths.dashboard, screen: RecordPaymentScreen(), save: _recordPayment);
const _newMember = DeskJob(path: RoutePaths.addMember, parent: RoutePaths.members, screen: AddMemberScreen(), save: _addMember);

/// Every page that closes itself once its work is saved.
final _closing = <String, DeskJob>{
  'Add Member': _newMember,
  'Edit Member': _edit,
  'removing a member': _remove,
  'Add Staff': const DeskJob(path: RoutePaths.addStaff, parent: RoutePaths.staff, screen: AddStaffScreen(), save: _addStaff),
  'Add Trainer': const DeskJob(path: RoutePaths.addTrainer, parent: RoutePaths.trainers, screen: AddTrainerScreen(), save: _addTrainer),
  'Record Payment': _payment,
  'Create Class': const DeskJob(path: RoutePaths.createClass, parent: RoutePaths.classes, screen: CreateClassScreen(), save: _createClass),
  'cancelling a class': DeskJob(
    path: '/classes/class-1',
    parent: RoutePaths.classes,
    screen: const ClassDetailScreen(classId: 'class-1'),
    save: _confirmed('Cancel Class', 'Yes, Cancel'),
  ),
  'Create Announcement': const DeskJob(
    path: RoutePaths.createAnnouncement,
    parent: RoutePaths.announcements,
    screen: CreateAnnouncementScreen(),
    save: _createAnnouncement,
  ),
};

/// Work whose answer may come after the desk has left the page.
final _leavable = <String, (DeskJob, String)>{
  'editing a member': (_edit, 'PUT'),
  'recording a payment': (_payment, 'POST'),
  'freezing a member': (_freeze, 'POST'),
  'removing a member': (_remove, 'DELETE'),
};

void main() {
  // With no page underneath, closing threw after the save: the desk stayed on the filled form.
  group('opened by its own address, a page closes to the one it belongs under once saved:', () {
    for (final MapEntry(key: name, value: job) in _closing.entries) {
      testWidgets(name, (tester) async {
        final desk = JobDesk(tester);
        await desk.openByAddress(job);

        await job.save(tester);

        expect(desk.writes, greaterThan(0), reason: 'it was saved');
        expect(tester.takeException(), isNull);
        expect(desk.address, job.parent);
      });
    }
  });

  // Only the members list was reloaded: the home screen kept the numbers from before the sale.
  testWidgets('a member added with a coach and sessions: the home number is read again after each', (tester) async {
    final desk = JobDesk(tester);
    // The member's packages are read between adding them and selling the sessions.
    final sale = holdAnswers(desk.server, method: 'GET');
    await desk.openFromHome(_newMember);

    await _sendNewMember(tester);
    expect(desk.homeReads, [0, 1], reason: 'the member is added');

    sale.release();
    await settle(tester);
    expect(desk.homeReads, [0, 1, 2], reason: 'the sessions are sold');
  });

  // A sale whose answer was a failure may still have been saved, so the numbers are read again
  // however it ends.
  for (final saved in [true, false]) {
    testWidgets('a sale ${saved ? 'saved' : 'refused'}: the home number is read again', (tester) async {
      final desk = JobDesk(tester);
      if (!saved) desk.server.adapter.onPost(ApiEndpoints.quickAssignPackage, respond: (_) => desk.server.adapter.error(409));
      await desk.openFromHome(_sale);

      await _sale.save(tester);

      expect(find.byKey(const ValueKey('assign-package')), saved ? findsNothing : findsOneWidget);
      expect(desk.homeReads, [0, 1]);
    });
  }

  // The reload went through the page's own ref, which is dead once the page is closed.
  group('the page is closed before the answer: no error, and the home number is still read again after', () {
    for (final MapEntry(key: name, value: (job, method)) in _leavable.entries) {
      testWidgets(name, (tester) async {
        final desk = JobDesk(tester);
        final held = holdAnswers(desk.server, method: method);
        await desk.openFromHome(job);
        await job.save(tester);
        desk.router.pop();
        await settle(tester);
        expect(desk.address, RoutePaths.dashboard);
        expect(desk.homeReads, [0]);

        held.release();
        await settle(tester);

        expect(tester.takeException(), isNull);
        expect(desk.homeReads, [0, 1]);
        expect(find.textContaining('went wrong'), findsNothing);
      });
    }
  });

  _leavingWhileAMemberIsAdded();
}

/// The coach and sessions the server was asked to sell to a new member.
List<Map<String, dynamic>> _sales(JobDesk desk) => [
      for (final sent in desk.server.adapter.recorded)
        if (sent.path == ApiEndpoints.quickAssignPackage) sent.bodyAsMap!,
    ];

/// Add Member sent, the answers to [method] requests held, and the page closed another way
/// than Back (the browser's own back button, a tapped notification).
Future<HeldAnswers> _closeWhileAdding(WidgetTester tester, JobDesk desk, {String method = 'POST'}) async {
  final held = holdAnswers(desk.server, method: method);
  await desk.openFromHome(_newMember);
  await _sendNewMember(tester);
  desk.router.go(RoutePaths.dashboard);
  await settle(tester);
  expect(find.byType(AddMemberScreen), findsNothing);
  return held;
}

/// Leaving used to create the member and stop there: the coach and sessions picked on the
/// form were never sold, and no message said so.
void _leavingWhileAMemberIsAdded() {
  testWidgets('Back does nothing while a member is being added, and the login details still show', (tester) async {
    final desk = JobDesk(tester);
    final held = holdAnswers(desk.server);
    await desk.openFromHome(_newMember);
    await _sendNewMember(tester);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(AddMemberScreen), findsOneWidget);

    held.release();
    await settle(tester);
    expect(_sales(desk), hasLength(1));
    expect(find.byKey(const ValueKey('first-login-dialog')), findsOneWidget);
  });

  // Closed while the member is saved (POST), or between that and the sale (GET: their packages are read).
  for (final method in ['POST', 'GET']) {
    testWidgets('page closed while adding a member (at the $method): the picked sessions are sold once, and said', (tester) async {
      final desk = JobDesk(tester);
      final held = await _closeWhileAdding(tester, desk, method: method);

      held.release();
      await settle(tester);

      expect(tester.takeException(), isNull);
      final sale = _sales(desk).single;
      expect((sale['memberId'], sale['trainerId'], sale['sessionCount']), ('new-user', longCoach.id, 8));
      expect(desk.homeReads.last, 2, reason: 'the home number is read again after the member and the sale');
      expect(find.text('Mona Ali was added with their coach and sessions. Give them a password from their page.'), findsOneWidget);
    });
  }

  testWidgets('page closed, and the server did not link the member to the gym: linked, then sold', (tester) async {
    final desk = JobDesk(tester);
    final adapter = desk.server.adapter;
    adapter.onPost(ApiEndpoints.identityStaffCreateUser, respond: (_) => adapter.created({'userId': 'new-user'}));
    adapter.onPost(ApiEndpoints.gymMembers(kGym), respond: (_) => adapter.noContent());
    final held = await _closeWhileAdding(tester, desk);

    held.release();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(_sales(desk), hasLength(1));
  });

  testWidgets('page closed, then the sale is refused: the desk is told the member has no sessions yet', (tester) async {
    final desk = JobDesk(tester);
    desk.server.adapter.onPost(ApiEndpoints.quickAssignPackage, respond: (_) => desk.server.adapter.error(409));
    final held = await _closeWhileAdding(tester, desk);

    held.release();
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(_sales(desk), hasLength(1));
    expect(find.text('Mona Ali was added, but the coach and sessions may not be saved. Check their page first, then add what is missing. Give them a password from there too.'), findsOneWidget);
    expect(desk.homeReads.last, 2, reason: 'the member was added');
  });

  test('the same two lines in Arabic', () {
    expect(memberAddedText('منى علي', withSessions: true, isArabic: true), 'تمت إضافة منى علي مع المدرب والحصص. اديله كلمة مرور من صفحته.');
    expect(
      memberAddedText('منى علي', withSessions: false, isArabic: true),
      'تمت إضافة منى علي، لكن المدرب والحصص ممكن ما اتسجلوش. بص على صفحة العضو الأول، وضيف اللي ناقص، واديله كلمة مرور من هناك.',
    );
  });

  final refusals = {
    'the server failed': (500, 'ERROR'),
    'the phone has an account already': (409, 'User.Phone.AlreadyExists'),
  };
  for (final MapEntry(key: why, value: (status, code)) in refusals.entries) {
    testWidgets('page closed, then the member is refused ($why): nothing is sold and the desk is told', (tester) async {
      final desk = JobDesk(tester);
      final adapter = desk.server.adapter;
      adapter.onPost(ApiEndpoints.identityStaffCreateUser, respond: (_) => adapter.error(status, code: code));
      final held = await _closeWhileAdding(tester, desk);

      held.release();
      await settle(tester);

      expect(_sales(desk), isEmpty);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  }
}
