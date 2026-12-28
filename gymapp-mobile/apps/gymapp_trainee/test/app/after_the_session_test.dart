import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('a session the coach logged', _confirmTests);
  group('rating a session', _ratingTests);
  group('how it felt', _feelTests);
}

void _confirmTests() {
  final dispute = ApiEndpoints.sessionMemberDispute('x5');

  memberTestInBothLanguages('that was not theirs: the member says so, with or without a reason', given: (app) {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
  }, (tester, app, isArabic) async {
    await app.tap(tester, find.text(isArabic ? 'ليست لي' : 'Not me'));
    expectOneLanguage(tester, app);
    await app.tap(tester, find.text(isArabic ? 'إرسال' : 'Send'));

    expect(app.server.sent('POST', dispute), [
      {'reason': ''},
    ]);
    expect(find.text(isArabic ? 'تم إبلاغ الاستقبال' : 'The desk has been told'), findsOneWidget);
  });

  memberTest('confirmed goes off the list, and the sessions left are read again', (tester, app) async {
    await app.open(tester);
    final before = app.server.reads(ApiEndpoints.myPackages);
    final sessions = [...(app.server.answers[ApiEndpoints.sessions] as Map)['items'] as List]
        .map((s) => {...s as Map<String, dynamic>, 'memberConfirmation': 'Confirmed'})
        .toList();
    app.server.answers[ApiEndpoints.sessions] = {'items': sessions, 'totalPages': 1};

    await app.tap(tester, find.text('تأكيد'));

    expect(find.text('ليست لي'), findsNothing);
    expect(app.server.reads(ApiEndpoints.myPackages), greaterThan(before));
  });
}

void _ratingTests() {
  final session = ApiEndpoints.sessionById(const SessionId('x4'));
  final log = ApiEndpoints.sessionMemberLog(const SessionId('x4'));

  memberTestInBothLanguages('starts from what the member moved, is sent, and the session then says it was rated', given: (app) {
    app.server.answers[session] = sessionDetailJson('x4');
  }, (tester, app, isArabic) async {
    await app.go(tester, '/schedule/sessions/x4');
    await app.tap(tester, find.text(isArabic ? 'أضف تقييمك' : 'Add feedback'));
    expectOneLanguage(tester, app);
    await app.tap(tester, find.byIcon(Icons.star).at(1));
    expect(find.byIcon(Icons.star), findsNWidgets(2));
    // The low end is on the right in Arabic.
    final toLow = Offset(isArabic ? 600 : -600, 0);
    await tester.drag(find.byType(Slider).first, toLow);
    await tester.drag(find.byType(Slider).last, -toLow);
    await tester.pump();
    app.server.answers[session] = {
      ...sessionDetailJson('x4'),
      'memberLog': {'id': 'm1', 'rating': 2},
    };

    await app.tap(tester, find.byType(FilledButton));

    expect(app.server.sent('POST', log), [
      {'rating': 2, 'satisfaction': 1, 'perceivedExertion': 10},
    ]);
    expect(app.at, '/schedule/sessions/x4');
    expect(find.text(isArabic ? 'تم التقييم' : 'Already rated'), findsOneWidget);
    await app.go(tester, '/schedule/feedback/x4');
    expectOneLanguage(tester, app);
    expect(find.byType(FilledButton), findsNothing);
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
      'memberLog': {'id': 'm1', 'perceivedExertion': 5, 'rating': 5},
    };
    await app.restart(tester);
    await app.go(tester, recap);

    expect(find.byKey(const Key('feel_thanks')), findsOneWidget);
    expect(find.text('قيّم مدربك'), findsNothing);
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
