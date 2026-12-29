import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('a session the coach logged', _confirmTests);
  group('a session the coach logged', _answeredElsewhereTests);
  group('rating a session', _ratingTests);
  group('how it felt', _feelTests);
}

void _confirmTests() {
  final dispute = ApiEndpoints.sessionMemberDispute('x5');

  memberTestInBothLanguages('that was not theirs: the member says so, with or without a reason', given: (app) {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
  }, (tester, app, isArabic) async {
    await app.tap(tester, find.text(isArabic ? 'ماحضرتش' : 'I was not there'));
    expectOneLanguage(tester, app);
    await app.tap(tester, find.text(isArabic ? 'إرسال' : 'Send'));

    expect(app.server.sent('POST', dispute), [
      {'reason': ''},
    ]);
    expect(find.text(isArabic ? 'تم إبلاغ الاستقبال' : 'The desk has been told'), findsOneWidget);
  });

  memberTestInBothLanguages('and "not there" was a mistake: until reception has answered, the session page takes it back',
      given: (app) {
    app.server.answers[ApiEndpoints.sessionById(const SessionId('x5'))] = {
      ...sessionDetailJson('x5'),
      'memberConfirmation': 'Disputed',
    };
  }, (tester, app, isArabic) async {
    await app.go(tester, '/schedule/sessions/x5');
    app.server.answers[ApiEndpoints.sessionById(const SessionId('x5'))] = {
      ...sessionDetailJson('x5'),
      'memberConfirmation': 'Confirmed',
    };

    await app.tap(tester, find.text(isArabic ? 'لا، حضرتها' : 'No, I was there'));

    expect(app.server.sent('POST', ApiEndpoints.sessionMemberConfirm('x5')), hasLength(1));
    expect(find.text(isArabic ? 'لا، حضرتها' : 'No, I was there'), findsNothing);
    expect(find.text(isArabic ? 'قيد المراجعة' : 'Under review'), findsNothing);
    expectOneLanguage(tester, app);
  });

  memberTest('looked at before it was objected to: its page says it is under review, not what it was', (tester, app) async {
    final page = ApiEndpoints.sessionById(const SessionId('x5'));
    app.server.answers[page] = {...sessionDetailJson('x5'), 'memberConfirmation': 'Pending'};
    await app.open(tester);
    await app.go(tester, '/schedule/sessions/x5');
    await app.go(tester, AppRoutes.home);
    app.server.answers[page] = {...sessionDetailJson('x5'), 'memberConfirmation': 'Disputed'};

    await app.tap(tester, find.text('ماحضرتش'));
    await app.tap(tester, find.text('إرسال'));
    await app.go(tester, '/schedule/sessions/x5');

    expect(find.text('قيد المراجعة'), findsOneWidget);
  });

  memberTest('confirmed goes off the list, and the sessions left are read again', (tester, app) async {
    await app.open(tester);
    // Read twice: what is running, for the sessions, and all of them, for the packages page.
    final before = app.server.reads(ApiEndpoints.myPackages);
    _allAre(app, 'Confirmed');

    await app.tap(tester, find.text('تأكيد'));

    expect(find.text('ماحضرتش'), findsNothing);
    await app.go(tester, AppRoutes.membership);
    expect(app.server.reads(ApiEndpoints.myPackages), before + 2);
  });
}

/// The sessions, all of them now [state] on the server.
void _allAre(MemberApp app, String state) {
  final sessions = [
    for (final s in (app.server.answers[ApiEndpoints.sessions] as Map)['items'] as List)
      {...s as Map<String, dynamic>, 'memberConfirmation': state},
  ];
  app.server.answers[ApiEndpoints.sessions] = {'items': sessions, 'totalPages': 1};
}

void _answeredElsewhereTests() {
  memberTestInBothLanguages('answered already (by the desk, or on the member\'s other phone) says so and goes off the list',
      (tester, app, isArabic) async {
    _allAre(app, 'Reversed');
    app.server.refuse(ApiEndpoints.sessionMemberConfirm('x5'), 409, 'Scheduling.MemberConfirmationNotPending');

    await app.tap(tester, find.text(isArabic ? 'تأكيد' : 'Confirm'));

    expect(find.text(isArabic ? 'الحصة دي اترد عليها قبل كده' : 'This session was already answered'), findsOneWidget);
    expect(find.text(isArabic ? 'ماحضرتش' : 'I was not there'), findsNothing);
    expectOneLanguage(tester, app);
  });
}

void _ratingTests() {
  final session = ApiEndpoints.sessionById(const SessionId('x4'));
  final log = ApiEndpoints.sessionMemberLog(const SessionId('x4'));

  memberTestInBothLanguages('what the member picked is sent, nothing else, and the session then shows their note', given: (app) {
    app.server.answers[session] = sessionDetailJson('x4');
  }, (tester, app, isArabic) async {
    await app.go(tester, '/schedule/sessions/x4');
    await app.tap(tester, find.text(isArabic ? 'قيّم مدربك' : 'Rate your coach'));
    expectOneLanguage(tester, app);
    await app.tap(tester, find.byKey(const Key('star_2')));
    expect(find.byIcon(Icons.star), findsNWidgets(2));
    await app.tap(tester, find.byKey(const Key('feel_9')));
    await tester.enterText(find.byType(TextField), '1 2 3');
    await tester.pump();
    app.server.answers[session] = {
      ...sessionDetailJson('x4'),
      'memberLog': {'id': 'm1', 'rating': 2, 'perceivedExertion': 9, 'personalNotes': '1 2 3'},
    };

    await app.tap(tester, find.byType(FilledButton));

    expect(app.server.sent('POST', log), [
      {'rating': 2, 'perceivedExertion': 9, 'personalNotes': '1 2 3'},
    ]);
    expect(app.at, '/schedule/sessions/x4');
    await app.tap(tester, find.text(isArabic ? 'رأيك اللي بعته' : 'What you sent'));
    expectOneLanguage(tester, app);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('1 2 3'), findsOneWidget);
  });
}

void _feelTests() {
  const recap = '/more/exercise-progress/session/s3';

  // One tap on a face hid the only way to rate the coach for that session.
  memberTest('sent with one tap still lets the member rate the coach, until they have', (tester, app) async {
    app.server.answers[ApiEndpoints.sessionById(const SessionId('s3'))] = {
      ...sessionDetailJson('s3'),
      'memberLog': {'id': 'm1', 'perceivedExertion': 5},
    };
    await app.open(tester);
    await app.go(tester, recap);
    await app.tap(tester, find.text('قيّم مدربك'));
    expect(app.at, '/schedule/feedback/s3');

    app.server.answers[ApiEndpoints.sessionById(const SessionId('s3'))] = {
      ...sessionDetailJson('s3'),
      'memberLog': {'id': 'm1', 'perceivedExertion': 5, 'rating': 5, 'personalNotes': 'x'},
    };
    await app.restart(tester);
    await app.go(tester, recap);

    expect(find.byKey(const Key('feel_thanks')), findsOneWidget);
    expect(find.text('قيّم مدربك'), findsNothing);
  });

  memberTest('where the gym does not rate its coaches the member is asked for a note, never for stars', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    app.server.answers[ApiEndpoints.sessionById(const SessionId('s3'))] = {
      ...sessionDetailJson('s3'),
      'memberLog': {'id': 'm1', 'perceivedExertion': 5},
    };
    await app.open(tester);
    await app.go(tester, recap);

    expect(find.text('قيّم مدربك'), findsNothing);
    await app.tap(tester, find.text('اكتب ملاحظة'));
    expect(find.byKey(const Key('star_1')), findsNothing);
    expect(find.text('ملاحظة لمدربك'), findsOneWidget);
  });

  memberTestInBothLanguages('that did not go says so, and can be tapped again', (tester, app, isArabic) async {
    app.server.refuse(ApiEndpoints.sessionMemberLog(const SessionId('s3')), 500);
    await app.go(tester, recap);
    await app.tap(tester, find.byKey(const Key('feel_3')));
    expect(find.text(isArabic ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'), findsOneWidget);

    app.server.recover(ApiEndpoints.sessionMemberLog(const SessionId('s3')));
    await app.tap(tester, find.byKey(const Key('feel_9')));

    expect(find.byKey(const Key('feel_thanks')), findsOneWidget);
    expectOneLanguage(tester, app);
  });
}
