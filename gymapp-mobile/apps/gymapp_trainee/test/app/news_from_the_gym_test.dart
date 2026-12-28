import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' hide ChatScreen;
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/communication/presentation/widgets/notification_bell.dart';

import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

/// The gym or the coach wrote something while the member was elsewhere: it is on the screen when
/// they look, not only after the app is closed and opened again.
void main() {
  MemberApp.setUpPhone();
  group('a chat the member had open before', _chatTests);
  group('announcements', _announcementTests);
  group('a notice', _noticeTests);
  group('a list the member looked at before', _otherListTests);
}

/// The desk took a payment, the door read the code, the coach gave a workout: each used to stay
/// off the screen the member had opened earlier until the app was closed.
void _otherListTests() {
  final visits = ApiEndpoints.myCheckInHistory(const GymId('gym-1'));

  for (final (what, screen, path, added, shows) in <(String, String, String, dynamic, String)>[
    (
      'payments',
      AppRoutes.membership,
      ApiEndpoints.myPayments,
      {
        'items': [paymentJson(), {...paymentJson(id: 'pay-2'), 'purpose': 'Membership'}],
      },
      'اشتراك العضوية',
    ),
    (
      'visits',
      AppRoutes.checkin,
      visits,
      [
        {...Samples.checkIn(), 'checkedInAt': '2026-12-27T10:00:00Z'},
      ],
      '27/12/2026',
    ),
    (
      'workouts from the coach',
      AppRoutes.workouts,
      ApiEndpoints.workoutAssignments,
      {
        'items': [
          {'id': 'a-2', 'trainerId': 'trainer-1', 'clientId': 'user-1', 'workoutId': 'w-2', 'status': 'Active', 'workout': {'id': 'w-2', 'name': 'يوم الضهر'}},
        ],
      },
      'يوم الضهر',
    ),
  ]) {
    memberTest('$what: what is new is there when they come back to the app, and stays when there is no signal',
        (tester, app) async {
      app.overrides.add(memberDataRefresherProvider
          .overrideWith((ref) => MemberDataRefresher(ref.container.invalidate, minGap: Duration.zero)));
      await app.open(tester);
      await app.go(tester, screen);
      expect(find.text(shows), findsNothing);
      app.server.answers[path] = added;

      await app.leaveAndComeBack(tester);
      expect(find.text(shows), findsOneWidget);

      app.server.refuse(path, 503);
      final before = app.server.reads(path);
      await app.leaveAndComeBack(tester);
      expect(app.server.reads(path), greaterThan(before));
      expect(find.text(shows), findsOneWidget);
    });
  }
}

final _messages = ApiEndpoints.messages(const ConversationId('conv-1'));
final _announcements = '${ApiEndpoints.gyms}/gym-1/announcements';

Map<String, dynamic> _message(String id, String text) => {
      'id': id,
      'conversationId': 'conv-1',
      'senderId': 'trainer-1',
      'content': text,
      'mediaType': 'None',
      'isRead': false,
      'sentAt': DateTime.utc(2026, 12, 20, 10, int.parse(id)).toIso8601String(),
    };

void _coachWrote(MemberApp app, List<String> texts) => app.server.answers[_messages] = {
      'items': [for (final (i, text) in texts.indexed) _message('$i', text)],
    };

Map<String, dynamic> _announcement(String title, {String text = 'الجيم'}) => {
      'id': title,
      'gymId': 'gym-1',
      'title': title,
      'content': text,
      'category': 'General',
      'publishedAt': '2026-12-20T10:00:00Z',
      'createdAt': '2026-12-20T10:00:00Z',
    };

void _announced(MemberApp app, List<Map<String, dynamic>> all) => app.server.answers[_announcements] = {'items': all};

void _chatTests() {
  Future<void> readOnce(WidgetTester tester, MemberApp app) async {
    _coachWrote(app, ['بكرة الساعة 6']);
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);
    await app.tap(tester, find.text('Coach Omar'));
    await app.tap(tester, find.byType(BackButton));
  }

  memberTest('has what the coach wrote since', (tester, app) async {
    await readOnce(tester, app);
    _coachWrote(app, ['بكرة الساعة 6', 'خليها 7']);
    app.liveChat.messageIn('conv-1');
    await MemberApp.settle(tester);

    await app.tap(tester, find.text('Coach Omar'));

    expect(find.text('خليها 7'), findsOneWidget);
  });

  memberTest('is at its end, on the newest message, also when it is long', (tester, app) async {
    final long = [for (var i = 0; i < 150; i++) 'رسالة $i'];
    _coachWrote(app, long);
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);
    await app.tap(tester, find.text('Coach Omar'));
    await app.tap(tester, find.byType(BackButton));
    _coachWrote(app, [...long, for (var i = 0; i < 40; i++) 'جديدة $i']);

    await app.tap(tester, find.text('Coach Omar'));

    expect(find.text('جديدة 39'), findsOneWidget);
  });

  memberTest('still open, has what came while the phone was in the pocket', (tester, app) async {
    await readOnce(tester, app);
    await app.tap(tester, find.text('Coach Omar'));
    _coachWrote(app, ['بكرة الساعة 6', 'خليها 7']);

    await app.leaveAndComeBack(tester);

    expect(find.text('خليها 7'), findsOneWidget);
  });
}

void _announcementTests() {
  for (final (moment, happens) in <(String, Future<void> Function(WidgetTester, MemberApp))>[
    ('when the member comes back to the app', (tester, app) => app.leaveAndComeBack(tester)),
    (
      'when the notice about it arrives',
      (tester, app) async {
        app.pushes.arrive();
        await MemberApp.settle(tester);
      }
    ),
    (
      'when home is pulled down',
      (tester, app) async {
        await tester.fling(find.byType(CustomScrollView), const Offset(0, 2500), 4000);
        await MemberApp.settle(tester);
      }
    ),
  ]) {
    memberTest('a new one is on home $moment', (tester, app) async {
      _announced(app, [_announcement('الجيم فاتح')]);
      await app.open(tester);
      expect(find.text('الجيم فاتح'), findsOneWidget);
      _announced(app, [_announcement('الجيم قافل بكرة')]);

      await happens(tester, app);

      expect(find.text('الجيم قافل بكرة'), findsOneWidget);
    });
  }

  memberTest('a long one can be read to its end', (tester, app) async {
    final text = [for (var i = 1; i <= 12; i++) 'سطر رقم $i من مواعيد الأسبوع'].join('\n');
    _announced(app, [_announcement('مواعيد', text: text)]);
    await app.open(tester);
    await app.go(tester, AppRoutes.announcements);

    final shown = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    );
    expect(shown.didExceedMaxLines, isFalse);
  });
}

void _noticeTests() {
  final bell = find.byType(NotificationBell);
  final read = ApiEndpoints.notificationMarkRead(const NotificationId('n1'));

  Future<void> openInbox(WidgetTester tester, MemberApp app) async {
    app.server.answers[ApiEndpoints.notifications] = {
      'items': [
        {
          'id': 'n1',
          'userId': 'user-1',
          'type': 'PackageLow',
          'title': 'باقتك قربت تخلص',
          'body': 'فاضل حصتين',
          'isRead': false,
          'createdAt': '2026-12-20T10:00:00Z',
        },
      ],
    };
    await app.open(tester);
    await app.go(tester, AppRoutes.notifications);
  }

  memberTest('opens its screen at once on a slow line, and is then read', (tester, app) async {
    await openInbox(tester, app);
    final answer = app.server.hold('PUT', read);

    await app.tap(tester, find.text('باقتك قربت تخلص'));

    expect(app.at, AppRoutes.membership);
    final before = app.server.reads(ApiEndpoints.notificationsUnreadCount);
    answer();
    await MemberApp.settle(tester);
    await app.go(tester, AppRoutes.home);
    expect(app.server.reads(ApiEndpoints.notificationsUnreadCount), greaterThan(before));
  });

  memberTest('all read, then leaving before the answer: the bell loses its number', (tester, app) async {
    await openInbox(tester, app);
    app.server.answers[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': 3, 'unreadMessages': 0};
    await app.go(tester, AppRoutes.home);
    await app.leaveAndComeBack(tester);
    expect(find.descendant(of: bell, matching: find.text('3')), findsOneWidget);
    await app.go(tester, AppRoutes.notifications);
    final answer = app.server.hold('PUT', ApiEndpoints.notificationsReadAll);
    await app.tap(tester, find.text('تعليم الكل كمقروء'));
    await app.go(tester, AppRoutes.home);

    app.server.answers[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': 0, 'unreadMessages': 0};
    answer();
    await MemberApp.settle(tester);

    expect(find.descendant(of: bell, matching: find.text('3')), findsNothing);
  });
}
