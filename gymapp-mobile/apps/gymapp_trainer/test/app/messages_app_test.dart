import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// Chats, the message to all clients and the notifications in the whole coach app, with messages
/// and alerts arriving while the coach looks.
late TestApiClient t;

const _chat = '/more/chat/conv-1';
final _messages = ApiEndpoints.messages(const ConversationId('conv-1'));
const _read = '/api/v1/communication/conversations/conv-1/read';

/// The server's clock: UTC, written without a zone.
/// As the server writes it: world time, marked with a Z.
String _utc(DateTime at) => at.toUtc().toIso8601String();

Future<CoachApp> _open(WidgetTester tester, String at, {bool withClient = true}) async {
  if (!withClient) {
    t.adapter.onGet(ApiEndpoints.gymMembers(kGym), respond: (_) => t.adapter.ok({'items': <Object>[], 'totalCount': 0}));
  }
  final app = await openCoachApp(tester, t,
      features: {FeatureFlagKeys.communicationChat, FeatureFlagKeys.communicationAnnouncements, FeatureFlagKeys.ptCoachRatings});
  await app.go(at);
  return app;
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('the list of chats', _chatListTests);
  group('an open chat', _chatTests);
  group('a chat message that did not go', _unsentTests);
  group('a message to all clients', _broadcastTests);
  group('notifications', _notificationTests);
}

void _chatListTests() {
  late Map<String, dynamic> chat;
  setUp(() {
    chat = Samples.conversation();
    t.adapter.onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok({'items': [chat]}));
  });

  Map<String, dynamic> message(String text, DateTime at) => {...Samples.message(), 'content': text, 'sentAt': _utc(at)};

  testWidgets('a new message shows in the list at once, and an old one says which day it is from', (tester) async {
    chat = {...chat, 'unreadCount': 0, 'lastMessage': message('See you', DateTime(2026, 3, 5, 9, 30))};
    final app = await _open(tester, AppRoutes.chatList);
    expect(find.text('Mar 5, 9:30 AM'), findsOneWidget);

    final now = DateTime.now();
    chat = {...chat, 'unreadCount': 3, 'lastMessage': message('Can we move it?', DateTime(now.year, now.month, now.day, 8, 5))};
    app.chat.received('conv-1');
    await app.settle();

    expect(find.text('Can we move it?'), findsOneWidget);
    expect(find.text('8:05 AM'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tapAndSettle(tester, find.text('Mona Ali'));
    expect(app.at, _chat);
  });

  testWidgets('chats that cannot load are never shown as "no conversations"', (tester) async {
    t = buildTestApiClient();
    var broken = true;
    t.adapter.onGet(ApiEndpoints.conversations,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok({'items': <Object>[]}));
    await _open(tester, AppRoutes.chatList);
    expect(find.text('No conversations'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('No conversations'), findsOneWidget);
  });
}

void _chatTests() {
  late List<Map<String, dynamic>> thread;
  late bool broken;

  setUp(() {
    broken = false;
    thread = [
      {...Samples.message(), 'id': 'm1', 'senderId': kTrainerId, 'content': 'Great session'},
    ];
    t.adapter
      ..onGet(_messages, respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok({'items': thread}))
      ..onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok({'items': [Samples.conversation()]}))
      ..onPut(_read, respond: (_) => t.adapter.noContent());
  });

  testWidgets("the client's answer appears by itself and is marked read; another client's does neither", (tester) async {
    final app = await _open(tester, _chat);
    expect(app.chat.joined, {'conv-1'});
    expect(app.sent('PUT', _read), hasLength(1));

    thread.insert(0, {...Samples.message(), 'id': 'm2', 'content': 'Thanks coach!'});
    app.chat.received('conv-other');
    await app.settle();
    expect(app.sent('PUT', _read), hasLength(1));
    app.chat.received('conv-1');
    await app.settle();

    expect(find.text('Thanks coach!'), findsOneWidget);
    expect(app.sent('PUT', _read), hasLength(2));
    await app.back();
    expect(app.chat.joined, isEmpty, reason: 'the phone stops listening to a chat that is closed');
  });

  testWidgets('the coach sees it when the client has read their message', (tester) async {
    final app = await _open(tester, _chat);
    expect(find.byIcon(Icons.check), findsOneWidget);

    thread.single['isRead'] = true;
    app.chat.readByClient('conv-other');
    await app.settle();
    expect(find.byIcon(Icons.done_all), findsNothing);
    app.chat.readByClient('conv-1');
    await app.settle();
    expect(find.byIcon(Icons.done_all), findsOneWidget);
  });

  testWidgets('a long chat opens on its last message', (tester) async {
    thread = [
      for (var i = 60; i > 0; i--)
        {...Samples.message(), 'id': 'm$i', 'content': 'message $i', 'sentAt': _utc(DateTime(2026, 4, 1, 0, i))},
    ];
    await _open(tester, _chat);
    expect(find.text('message 60').hitTestable(), findsOneWidget);
    expect(find.text('message 1'), findsNothing);
  });

  testWidgets('a chat that cannot load can be tried again, and an empty one says how to begin', (tester) async {
    broken = true;
    await _open(tester, _chat);
    expect(find.text('Start the conversation'), findsNothing);

    broken = false;
    thread = [];
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('Start the conversation'), findsOneWidget);
  });
}

void _broadcastTests() {
  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tapAndSettle(tester, find.text('Send to All Clients'));
  }

  testWidgets('after one is sent the coach can write another, starting empty', (tester) async {
    t.adapter.onPost(ApiEndpoints.broadcast, respond: (_) => t.adapter.ok(null));
    final app = await _open(tester, AppRoutes.broadcast);

    await send(tester, 'The gym closes at 9 today');
    expect(find.text('Message sent!'), findsOneWidget);
    await tapAndSettle(tester, find.text('Send another'));

    expect(find.text('The gym closes at 9 today'), findsNothing);
    await tapAndSettle(tester, find.text('Send to All Clients'));
    expect(app.sent('POST', ApiEndpoints.broadcast), hasLength(1), reason: 'an empty one is not sent');
  });

  testWidgets('a coach with no clients is told so, not to try again', (tester) async {
    final app = await _open(tester, AppRoutes.broadcast, withClient: false);
    await send(tester, 'Hello');
    expect(find.text('You have no clients to send this to yet.'), findsOneWidget);
    expect(app.sent('POST', ApiEndpoints.broadcast), isEmpty);
  });
}

void _notificationTests() {
  late List<Map<String, dynamic>> inbox;
  late int unread;
  final bell = find.byIcon(Icons.notifications_outlined);

  Map<String, dynamic> alert(String id, String title, Map<String, String> data, DateTime at) => {
        'id': id,
        'userId': kTrainerId,
        'title': title,
        'body': 'about $title',
        'type': 'TrainerFeedback',
        'data': data,
        'isRead': false,
        'createdAt': _utc(at),
      };

  setUp(() {
    unread = 0;
    inbox = [alert('old', 'Session Completed', {'memberId': kClientId}, DateTime(2026, 3, 5, 21, 30))];
    t.adapter
      ..onGet(ApiEndpoints.notifications, respond: (_) => t.adapter.ok({'items': inbox}))
      ..onGet(ApiEndpoints.notificationsUnreadCount, respond: (_) => t.adapter.ok({'unreadNotifications': unread}))
      ..onPut(ApiEndpoints.notificationMarkRead(const NotificationId('new')), respond: (_) => t.adapter.noContent());
  });

  testWidgets('one that arrives now is counted on the bell and in the open list, and opens the ratings', (tester) async {
    final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.ptCoachRatings});
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('0')), findsNothing);

    unread = 100;
    app.push.arrive({'type': 'trainer_rated'});
    await app.settle();
    expect(find.text('99+'), findsOneWidget);

    await tapAndSettle(tester, bell);
    expect(find.text('Mar 5, 9:30 PM'), findsOneWidget);
    final now = DateTime.now();
    inbox.insert(0, alert('new', 'New Rating Received', {'trainerId': kTrainerId, 'stars': '5'},
        DateTime(now.year, now.month, now.day, 0, 10)));
    app.push.arrive({'type': 'trainer_rated'});
    await app.settle();
    expect(find.text('12:10 AM'), findsOneWidget);

    await tapAndSettle(tester, find.text('New Rating Received'));
    expect(app.at, AppRoutes.myRatings);
  });
}

void _unsentTests() {
  setUp(() => t.adapter
    ..onGet(_messages, respond: (_) => t.adapter.ok({'items': <Object>[]}))
    ..onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok({'items': [Samples.conversation()]}))
    ..onPut(_read, respond: (_) => t.adapter.noContent()));

  /// The coach sends a message on a slow network; the server refuses it once the returned function is called.
  Future<void Function()> sendsOneThatFails(WidgetTester tester) async {
    final answer = Completer<void>();
    t.adapter.onPost(_messages, respond: (_) => t.adapter.error(500));
    t.apiClient.dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) async {
      if (request.method == 'POST' && request.path == _messages) await answer.future;
      handler.next(request);
    }));
    await tester.enterText(find.byType(TextField), 'See you at 6');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    return answer.complete;
  }

  testWidgets('one that could not be sent goes back in the box, before what was typed since', (tester) async {
    await _open(tester, _chat);
    final answer = await sendsOneThatFails(tester);
    await tester.enterText(find.byType(TextField), 'Bring a towel');

    answer();
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'See you at 6\nBring a towel');
    expect(find.text('Could not send the message. Try again.'), findsOneWidget);
  });

  testWidgets('a coach who left the chat is told that the last one was not sent', (tester) async {
    final app = await _open(tester, _chat);
    final answer = await sendsOneThatFails(tester);
    await app.back();

    answer();
    await app.settle();

    expect(app.at, isNot(_chat));
    expect(find.text('Could not send the message. Try again.'), findsOneWidget);
  });
}
