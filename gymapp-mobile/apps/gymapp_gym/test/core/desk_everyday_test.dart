import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/desk_jobs.dart' show settle;
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

final _announcements = ApiEndpoints.gymAnnouncements(kGym);

void main() {
  useDeskPhone();
  _resumeTests();
  _englishTests();
  _pickerTests();
  _emptyGymTests();
}

void _resumeTests() {
  testWidgets('a tablet put away and picked up again reads its numbers again; put away it asks for nothing', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    app.server.api.adapter.recorded.clear();
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(app.server.reads, isEmpty);

    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
    expect(app.server.reads, contains(ApiEndpoints.packageInterest));
    await app.close();
  });
}

void _englishTests() {
  testWidgets('an English desk reads what the server says is wrong, but never a crash', (tester) async {
    final app = DeskApp(tester, role: 'owner', words: GymWords.english);
    await app.open(RoutePaths.createAnnouncement);
    await tester.enterText(find.byType(TextFormField).at(0), 'Closed on Friday');
    await tester.enterText(find.byType(TextFormField).at(1), 'See you on Saturday.');
    final api = app.server.api.adapter;
    for (final (status, sent, read) in const [
      (400, 'The title is too long.', 'The title is too long.'),
      (400, 'Something went wrong.', 'Some details are not right. Check them and try again.'),
      (500, 'NullReferenceException at Gyms', 'The server had a problem. Please try again shortly.'),
    ]) {
      api.instead(_announcements).postWith((_) => api.error(status, code: 'X', message: sent));
      await app.tapText('Send Announcement');
      expect(find.text(read), findsOneWidget, reason: '$status $sent');
      await app.messageGone();
    }
    await app.close();
  });
}

void _pickerTests() {
  // The sessions would have been sold with a coach nobody picked for this member.
  testWidgets('changing the member on a sale forgets the coach picked for the first one', (tester) async {
    final app = DeskApp(tester)..server.answersGet(ApiEndpoints.sessionPackages, <Object>[]);
    await app.open('${RoutePaths.assignPackage}?memberId=$kMemberId');
    await app.tap(find.byKey(const ValueKey('trainer-dropdown')));
    await app.tapText('عمر سعيد');
    await app.tap(find.byKey(const ValueKey('template-tpl-1')));
    final sell = find.byKey(const ValueKey('assign-package'));
    expect(app.enabled(sell), isTrue);

    await app.tapText('تغيير');
    expect(app.enabled(sell), isFalse);
    await tester.enterText(find.byKey(const ValueKey('member-search')), 'منى');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await app.tapText('منى علي');
    expect(app.enabled(sell), isFalse, reason: 'their coach is still to be picked');
    expect(find.text('اختر المدرب'), findsOneWidget);
    await app.close();
  });

  testWidgets('a search that failed says so, not that nobody matches; one letter searches nothing', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.assignPackage);
    app.connected(false);
    Future<void> search(String text) async {
      await tester.enterText(find.byKey(const ValueKey('member-search')), text);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    await search('م');
    expect(find.text('تعذر البحث، حاول مرة أخرى'), findsNothing);
    await search('منى');
    expect(find.text('تعذر البحث، حاول مرة أخرى'), findsOneWidget);
    expect(find.text('لا يوجد عضو بهذا البحث'), findsNothing);
    await app.close();
  });
}

void _emptyGymTests() {
  // Somebody who had only asked to join stood in the list like the gym's own coaches.
  testWidgets('a coach still waiting to be accepted is marked in the coach list', (tester) async {
    final app = DeskApp(tester)
      ..server.answersGet(ApiEndpoints.gymTrainers(kGym), [
        coachJson(GymWords.arabic),
        {...coachJson(GymWords.arabic), 'trainerId': 'coach-new', 'status': 'Pending', 'firstName': 'طارق'},
      ]);
    await app.open(RoutePaths.trainers);
    final cards = find.byType(AppCard);
    expect(find.descendant(of: cards.at(0), matching: find.text('لسه ما اتقبلش')), findsNothing);
    expect(find.descendant(of: cards.at(1), matching: find.text('لسه ما اتقبلش')), findsOneWidget);
    await app.close();
  });

  testWidgets('a new gym with no coaches or classes: who may add them gets the button, reception is not sent to a closed page', (tester) async {
    for (final (role, classesButton) in [('owner', findsOneWidget), ('receptionist', findsNothing)]) {
      final app = DeskApp(tester, role: role)
        ..server.answersGet(ApiEndpoints.gymTrainers(kGym), <Object>[])
        ..server.answersGet(ApiEndpoints.gymClasses(kGym), <Object>[]);
      await app.open(RoutePaths.classes);
      expect(find.text('لا توجد حصص'), findsOneWidget);
      expect(find.byType(FloatingActionButton), classesButton, reason: role);
      await app.go(RoutePaths.trainers);
      expect(find.byType(EmptyState), findsOneWidget);
      await app.tap(find.descendant(of: find.byType(EmptyState), matching: find.byType(AppButton)));
      expect(app.address, RoutePaths.addTrainer, reason: role);
      await app.close();
    }
  });
}
