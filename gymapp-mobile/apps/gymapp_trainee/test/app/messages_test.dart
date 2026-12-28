import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' hide ChatScreen;
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/communication/presentation/widgets/notification_bell.dart';

import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('the list of chats', _listTests);
  group('a chat with the coach', _chatTests);
  group('an open chat', _liveChatTests);
  group('starting a chat', _startTests);
  group('writing to the coach', _writingTests);
  group('the bell', _bellTests);
  group('the notices', _inboxTests);
}

final _messages = ApiEndpoints.messages(const ConversationId('conv-1'));
final _read = '${ApiEndpoints.conversationById(const ConversationId('conv-1'))}/read';

Map<String, dynamic> _message(String id, String text, {bool mine = false, int minute = 0}) => {
      'id': id,
      'conversationId': 'conv-1',
      'senderId': mine ? 'user-1' : 'trainer-1',
      'content': text,
      'mediaType': 'None',
      'isRead': false,
      'sentAt': '2026-12-20T10:${'$minute'.padLeft(2, '0')}:00Z',
    };

Map<String, dynamic> _conversation(String id, String coach, {required int day, int unread = 0}) => {
      'id': id,
      'gymId': 'gym-1',
      'type': 'Direct',
      'participants': [
        {'userId': 'user-1', 'name': 'Mona Ali', 'role': 'Trainee'},
        {'userId': 'coach-of-$id', 'name': coach, 'role': 'Trainer'},
      ],
      'unreadCount': unread,
      'createdAt': '2026-12-01T10:00:00Z',
      'updatedAt': '2026-12-01T10:00:00Z',
      'lastMessageAt': '2026-12-${day}T10:00:00Z',
      'lastMessage': _message('last-$id', 'آخر رسالة من $id'),
    };

/// The chat with Omar holds these, the newest first as the server sends them.
void _omarWrote(MemberApp app, List<Map<String, dynamic>> newestFirst) => app.server.answers[_messages] = {'items': newestFirst};

Future<void> _openChat(WidgetTester tester, MemberApp app) async {
  await app.go(tester, AppRoutes.chat);
  await app.tap(tester, find.text('Coach Omar'));
}

void _listTests() {
  // The page said conversations would show up here, and gave no way to start one.
  memberTest('with no talk yet, one tap writes to the coach', (tester, app) async {
    app.server.answers[ApiEndpoints.conversations] = {'items': <Object>[]};
    app.server.replies['POST ${ApiEndpoints.conversations}'] = 'c1';
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);

    await app.tap(tester, find.text('ابعت رسالة لمدربك'));

    expect((app.server.sent('POST', ApiEndpoints.conversations).single as Map)['participant2'], isNotEmpty);
    expect(find.byType(TextField), findsOneWidget, reason: 'the place to write');
  });

  memberTest('has the newest talk on top, and a number only on what was not read', (tester, app) async {
    app.server.answers[ApiEndpoints.conversations] = {
      'items': [_conversation('old', 'سارة', day: 10), _conversation('new', 'عمر', day: 20, unread: 4), _conversation('mid', '', day: 15)],
    };
    await app.open(tester);

    await app.go(tester, AppRoutes.chat);

    final rows = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect([for (final row in rows) (row.title! as Text).data], ['عمر', 'محادثة', 'سارة']);
    expect([for (final row in rows) row.trailing != null], [true, false, false]);
    expect(find.text('4'), findsOneWidget);
  });

  memberTest('shows a message that arrives while it is open', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.chat);

    app.server.answers[ApiEndpoints.conversations] = {
      'items': [_conversation('new', 'عمر', day: 20, unread: 1)],
    };
    app.liveChat.messageIn('new');
    await MemberApp.settle(tester);

    expect(find.text('آخر رسالة من new'), findsOneWidget);
  });
}

void _chatTests() {
  memberTest('opens with the coach\'s name, the oldest message first, and is marked read', (tester, app) async {
    _omarWrote(app, [_message('2', 'الثانية', minute: 5), _message('1', 'الأولى')]);
    await app.open(tester);

    await _openChat(tester, app);

    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Coach Omar')), findsOneWidget);
    expect(tester.getTopLeft(find.text('الأولى')).dy, lessThan(tester.getTopLeft(find.text('الثانية')).dy));
    expect(app.server.sent('PUT', _read), hasLength(1));
  });

  for (final (how, leave) in [
    ('the arrow', (WidgetTester tester, MemberApp app) => app.tap(tester, find.byType(BackButton))),
    (
      'the phone\'s own back',
      (WidgetTester tester, MemberApp app) async {
        await tester.binding.handlePopRoute();
        await MemberApp.settle(tester);
      }
    ),
  ]) {
    memberTest('$how goes back to the list, and the app stops listening to that chat', (tester, app) async {
      await app.open(tester);
      await _openChat(tester, app);
      expect(app.liveChat.joined, {'conv-1'});

      await leave(tester, app);

      expect(app.at, AppRoutes.chat);
      expect(find.text('المحادثات'), findsOneWidget);
      expect(app.liveChat.joined, isEmpty);
    });
  }
}

void _liveChatTests() {
  memberTest('a message that comes in is there at once and marked read; one for another chat reloads nothing',
      (tester, app) async {
    await app.open(tester);
    await _openChat(tester, app);
    final before = app.server.reads(_messages);

    app.liveChat.messageIn('conv-2');
    await MemberApp.settle(tester);
    expect(app.server.reads(_messages), before);

    _omarWrote(app, [_message('2', 'فينك؟', minute: 5), _message('1', 'الأولى')]);
    app.liveChat.messageIn('conv-1');
    await MemberApp.settle(tester);
    expect(find.text('فينك؟'), findsOneWidget);
    expect(app.server.sent('PUT', _read), hasLength(2));
  });

  memberTest('the member sees when the coach has read what they wrote', (tester, app) async {
    _omarWrote(app, [_message('1', 'جاية بكرة', mine: true)]);
    await app.open(tester);
    await _openChat(tester, app);
    expect((find.byIcon(Icons.check).evaluate().length, find.byIcon(Icons.done_all).evaluate().length), (1, 0));

    _omarWrote(app, [{..._message('1', 'جاية بكرة', mine: true), 'isRead': true}]);
    app.liveChat.readIn('conv-2');
    await MemberApp.settle(tester);
    expect(find.byIcon(Icons.done_all), findsNothing);
    app.liveChat.readIn('conv-1');
    await MemberApp.settle(tester);

    expect((find.byIcon(Icons.check).evaluate().length, find.byIcon(Icons.done_all).evaluate().length), (0, 1));
  });

  memberTestInBothLanguages('empty, full or failing, it is in the member\'s language', (tester, app, isArabic) async {
    await _openChat(tester, app);
    expectOneLanguage(tester, app);

    _omarWrote(app, []);
    app.liveChat.messageIn('conv-1');
    await MemberApp.settle(tester);
    expect(find.text(isArabic ? 'لا توجد رسائل بعد' : 'No messages yet'), findsOneWidget);
    expectOneLanguage(tester, app);

    app.server.refuse(_messages, 500);
    await app.go(tester, AppRoutes.home);
    await _openChat(tester, app);
    expectOneLanguage(tester, app);
  });
}

void _startTests() {
  final button = find.byIcon(Icons.chat_bubble_outline);
  for (final (where, address, path) in const [
    ('the coach\'s page', '/more/trainer/trainer-1', 'conv-1'),
    ('the next session on home', AppRoutes.home, 'conv-1'),
  ]) {
    memberTest('from $where opens the talk with that coach', (tester, app) async {
      app.server.replies['POST ${ApiEndpoints.conversations}'] = path;
      await app.open(tester);
      await app.go(tester, address);

      await app.tap(tester, button);

      expect(app.server.sent('POST', ApiEndpoints.conversations), [
        {'gymId': 'gym-1', 'participant2': 'trainer-1'},
      ]);
      expect((app.at, find.text('Great session today!').evaluate().length), (AppRoutes.chat, 1));
    });

    memberTest('from $where that did not work says so and stays there', (tester, app) async {
      await app.open(tester);
      await app.go(tester, address);
      app.server.refuse(ApiEndpoints.conversations, 500);

      await app.tap(tester, button);

      expect(find.text('تعذر بدء المحادثة. حاول مرة أخرى.'), findsOneWidget);
      expect(app.at, address);
    });

    // It was there, and could only answer "could not start the chat".
    memberTest('is not offered on $where in a gym without chat', (tester, app) async {
      app.server.answers[ApiEndpoints.featureFlagsMe] =
          flags({for (final key in everyFlag) key: key != FeatureFlagKeys.communicationChat});
      await app.open(tester);
      await app.go(tester, address);

      expect(button, findsNothing);
    });
  }
}

void _writingTests() {
  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump(const Duration(milliseconds: 50));
  }

  memberTest('on a slow line the message is there with a clock, and cannot be sent twice', (tester, app) async {
    _omarWrote(app, [_message('1', 'مستنيك')]);
    await app.open(tester);
    await _openChat(tester, app);
    final answer = app.server.hold('POST', _messages);

    await write(tester, 'جاية');
    expect(find.text('جاية'), findsOneWidget);
    expect(find.byIcon(Icons.access_time), findsOneWidget);
    expect(find.byIcon(Icons.send), findsNothing);

    _omarWrote(app, [_message('2', 'جاية', mine: true, minute: 5), _message('1', 'مستنيك')]);
    answer();
    await MemberApp.settle(tester);
    expect(find.text('جاية'), findsOneWidget);
    expect(find.byIcon(Icons.access_time), findsNothing);
    expect(find.byIcon(Icons.send), findsOneWidget);
    expect(app.server.sent('POST', _messages), hasLength(1));
  });

  memberTest('a long talk opens on its last message, and stays on it when one is sent', (tester, app) async {
    final talk = [for (var i = 1; i <= 40; i++) _message('$i', 'رسالة رقم $i', minute: i)];
    _omarWrote(app, talk.reversed.toList());
    await app.open(tester);
    tester.view.physicalSize = const Size(600, 900);
    await _openChat(tester, app);
    expect(find.text('رسالة رقم 40').hitTestable(), findsOneWidget);
    expect(find.text('رسالة رقم 1'), findsNothing);

    final mine = _message('41', 'جاية', mine: true, minute: 50);
    _omarWrote(app, [mine, ...talk.reversed]);
    await write(tester, 'جاية');
    await MemberApp.settle(tester);

    expect(find.text('جاية').hitTestable(), findsOneWidget);
  });

  memberTest('spaces alone are not a message', (tester, app) async {
    await app.open(tester);
    await _openChat(tester, app);

    await write(tester, '   ');

    expect(app.server.sent('POST', _messages), isEmpty);
  });

  // It was overwritten by the message that did not go.
  memberTest('what the member started to write while a message failed is kept', (tester, app) async {
    await app.open(tester);
    await _openChat(tester, app);
    app.server.refuse(_messages, 500);
    final answer = app.server.hold('POST', _messages);
    await write(tester, 'جاية');

    await tester.enterText(find.byType(TextField), 'الساعة كام؟');
    answer();
    await MemberApp.settle(tester);

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'جاية\nالساعة كام؟');
  });

  memberTestInBothLanguages('a message that did not go says so', (tester, app, isArabic) async {
    await _openChat(tester, app);
    app.server.refuse(_messages, 500);
    await write(tester, '123');
    await MemberApp.settle(tester);

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.descendant(of: find.byType(ListView), matching: find.text('123')), findsNothing, reason: 'it did not go');
    app.server.recover(_messages);
    expectOneLanguage(tester, app);
  });
}

void _bellTests() {
  Finder onBell(String text) => find.descendant(of: find.byType(NotificationBell), matching: find.text(text));

  for (final (unread, shows) in const [(1, '1'), (99, '99'), (100, '99+')]) {
    memberTest('$unread not read yet shows "$shows"', (tester, app) async {
      app.server.answers[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': unread, 'unreadMessages': 7};
      await app.open(tester);

      expect(onBell(shows), findsOneWidget);
    });
  }

  memberTest('has no number when all is read, gets one the moment a notice arrives, and opens the notices',
      (tester, app) async {
    app.server.answers[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': 0, 'unreadMessages': 0};
    await app.open(tester);
    expect(onBell('0'), findsNothing);

    app.server.answers[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': 1, 'unreadMessages': 0};
    app.pushes.arrive();
    await MemberApp.settle(tester);
    expect(onBell('1'), findsOneWidget);

    await app.tap(tester, find.byType(NotificationBell));
    expect(app.at, AppRoutes.notifications);
  });
}

void _inboxTests() {
  Map<String, dynamic> read(bool isRead) => {
        'items': [notificationJson(isRead: isRead)],
      };

  memberTest('a new one shows up while the list is open', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.notifications);

    app.server.answers[ApiEndpoints.notifications] = {
      'items': [
        {...notificationJson(id: 'notif-2', type: 'PackageLow'), 'titleAr': 'باقتك قربت تخلص'},
        notificationJson(),
      ],
    };
    app.pushes.arrive();
    await MemberApp.settle(tester);

    expect(find.text('باقتك قربت تخلص'), findsOneWidget);
  });

  memberTest('opening one takes it off the bell', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.notifications);
    app.server.answers
      ..[ApiEndpoints.notifications] = read(true)
      ..[ApiEndpoints.notificationsUnreadCount] = {'unreadNotifications': 2, 'unreadMessages': 0};

    await app.tap(tester, find.text('تذكير بالحصة'));

    expect(app.server.sent('PUT', ApiEndpoints.notificationMarkRead(const NotificationId('notif-1'))), hasLength(1));
    expect(app.at, AppRoutes.schedule);
    await app.go(tester, AppRoutes.home);
    expect(find.descendant(of: find.byType(NotificationBell), matching: find.text('2')), findsOneWidget);
  });

  memberTest('"mark all read" clears the list, and says so when it could not', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.notifications);
    app.server.refuse(ApiEndpoints.notificationsReadAll, 500);
    await app.tap(tester, find.text('تعليم الكل كمقروء'));
    expect(find.text('حصلت مشكلة. جرّب تاني بعد شوية.'), findsOneWidget);

    app.server
      ..recover(ApiEndpoints.notificationsReadAll)
      ..answers[ApiEndpoints.notifications] = read(true);
    await app.tap(tester, find.text('تعليم الكل كمقروء'));

    expect(tester.widget<ListTile>(find.byType(ListTile)).trailing, isNull);
  });
}
