import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import 'member_app.dart';

/// On a slow line the member taps and goes to another screen before the answer comes. What they
/// sent went through: they used to read "could not send, try again" and send it a second time, or
/// to come back to a screen that did not have it.
void main() {
  MemberApp.setUpPhone();
  group('leaving before the answer comes', () {
    _requestTests();
    _savedTests();
  });
}

void _requestTests() {
  const failed = 'تعذّر الإرسال، حاول مرة أخرى';

  for (final (what, from, press, path, reloads, says) in <(String, String, Finder Function(), String, String, String?)>[
    (
      'confirming a session',
      AppRoutes.home,
      () => find.text('تأكيد'),
      ApiEndpoints.sessionMemberConfirm('x5'),
      ApiEndpoints.sessions,
      'تم تأكيد الحصة',
    ),
    (
      'saying how a session felt',
      '/more/exercise-progress/session/s3',
      () => find.byKey(const Key('feel_7')),
      ApiEndpoints.sessionMemberLog(const SessionId('s3')),
      ApiEndpoints.sessionById(const SessionId('s3')),
      null,
    ),
    (
      'asking to renew',
      AppRoutes.membership,
      () => find.byType(InterestButton).first,
      ApiEndpoints.packageInterest,
      ApiEndpoints.packageInterestMine,
      'تم! سيتواصل معك الاستقبال قريبًا',
    ),
  ]) {
    memberTest('$what, then leaving, is not told as failed, and what it changed is read again', (tester, app) async {
      app.server.answers
        ..[ApiEndpoints.myPackages] = {
          'items': [
            {...runningPackageJson(), 'remainingSessions': 1},
          ],
        }
        ..[ApiEndpoints.packageTemplates] = <dynamic>[]
        ..[ApiEndpoints.sessionById(const SessionId('s3'))] = sessionDetailJson('s3');
      app.server.replies['POST ${ApiEndpoints.packageInterest}'] = {'id': 'lead-1', 'notifiedDesk': true, 'alreadyPending': false};
      await app.open(tester);
      await app.go(tester, from);
      final answer = app.server.hold('POST', path);
      await app.tap(tester, press());
      expect(app.server.sent('POST', path), hasLength(1));

      await app.go(tester, AppRoutes.settings);
      final before = app.server.reads(reloads);
      answer();
      await MemberApp.settle(tester);

      expect(find.text(failed), findsNothing);
      if (says != null) expect(find.text(says), findsOneWidget);
      await app.go(tester, from);
      expect(app.server.reads(reloads), greaterThan(before));
    });
  }
}

void _savedTests() {
  memberTest('a message sent on the way out of the chat is there when the member comes back', (tester, app) async {
    final messages = ApiEndpoints.messages(const ConversationId('conv-1'));
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);
    await app.tap(tester, find.text('Coach Omar'));
    final answer = app.server.hold('POST', messages);
    await tester.enterText(find.byType(TextField), 'جاية');
    await tester.pump();
    await app.tap(tester, find.byIcon(Icons.send));
    await app.tap(tester, find.byType(BackButton));

    app.server.answers[messages] = {
      'items': [
        {'id': 'm2', 'conversationId': 'conv-1', 'senderId': 'user-1', 'content': 'جاية', 'mediaType': 'None', 'isRead': false, 'sentAt': '2026-12-20T10:00:00Z'},
      ],
    };
    answer();
    await MemberApp.settle(tester);
    await app.tap(tester, find.text('Coach Omar'));

    expect(find.text('جاية'), findsOneWidget);
  });

  memberTest('a measurement saved on the way out is in the member\'s progress', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.logMeasurements);
    final answer = app.server.hold('POST', ApiEndpoints.bodyMetrics);
    await tester.enterText(find.byKey(const ValueKey('metric-weight')), '76');
    await tester.pump();
    await app.tap(tester, find.byKey(const ValueKey('save-measurements')));
    await app.go(tester, AppRoutes.home);
    final before = app.server.reads(ApiEndpoints.progressJourney);

    answer();
    await MemberApp.settle(tester);
    await app.go(tester, AppRoutes.progress);

    expect(app.server.reads(ApiEndpoints.progressJourney), greaterThan(before));
  });
}
