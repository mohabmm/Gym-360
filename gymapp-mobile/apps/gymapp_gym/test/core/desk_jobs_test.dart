import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/announcements/presentation/screens/create_announcement_screen.dart';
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
  await tapAndSettle(tester, find.byKey(const ValueKey('member-added-done')));
}

/// Fills in the member, their coach and 8 sessions, and sends them.
Future<void> _sendNewMember(WidgetTester tester) async {
  await fillForm(tester, ['Mona', 'Ali', '01012345678', 'mona@mail.eg']);
  await _pickCoach(tester, find.byKey(const ValueKey('assign-trainer')));
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '8');
  await _send(tester);
}

Future<void> _assignFromProfile(WidgetTester tester) async {
  await tapAndSettle(tester, find.text('Assign Trainer'));
  await _pickCoach(tester, find.byKey(const ValueKey('assign-trainer')));
  await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '8');
  await tapAndSettle(tester, find.byKey(const ValueKey('assign-confirm')));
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
final _assign = DeskJob(path: _memberPage, parent: RoutePaths.members, screen: _memberProfile, save: _assignFromProfile);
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

  // "Assign Trainer" stayed on the profile after a sale whose answer was a failure although
  // it was saved, so the numbers are read again however the dialog ends.
  for (final saved in [true, false]) {
    testWidgets('the Assign Trainer dialog closed (sale ${saved ? 'saved' : 'refused, then cancelled'}): the home number is read again', (tester) async {
      final desk = JobDesk(tester);
      if (!saved) desk.server.adapter.onPost(ApiEndpoints.quickAssignPackage, respond: (_) => desk.server.adapter.error(409));
      await desk.openFromHome(_assign);

      await _assign.save(tester);
      if (!saved) await tapAndSettle(tester, _button('Cancel'));

      expect(find.byKey(const ValueKey('assign-confirm')), findsNothing);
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
}
