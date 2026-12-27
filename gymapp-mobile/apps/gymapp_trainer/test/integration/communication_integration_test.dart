import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' hide ChatScreen;
import 'package:gymapp_trainer/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/broadcast_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/chat_list_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/chat_screen.dart';

import 'helpers/coach_page.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// Chats and the message to all clients, in a gym that has them switched on. (These tests used to
/// send the requests themselves, so the screens could break without a failure.)
late TestApiClient t;

const _chat = ConversationId('conv-1');

Map<String, dynamic> _message(String id, String from, String text, String at, {bool read = false}) =>
    {...Samples.message(), 'id': id, 'senderId': from, 'content': text, 'sentAt': at, 'isRead': read};

Future<void> _open(WidgetTester tester, Widget page) async {
  // No live connection: the server's hub is not part of these tests.
  final container = (await tester.runAsync(
    () => signedInCoach(t, overrides: [chatRealtimeProvider.overrideWithValue(null)]),
  ))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page);
}

void main() {
  setUp(() => t = buildTestApiClient());
  _chatListTests();
  group('a chat', _chatTests);
  group('a message to all clients', _broadcastTests);
}

void _chatListTests() {
  testWidgets('the newest chat is on top, with the client, their last words and what is not read yet', (tester) async {
    t.adapter.onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok({
          'items': [
            {
              ...Samples.conversation(),
              'id': 'conv-old',
              'participants': [
                {'userId': 'client-2', 'name': 'Sara Adel', 'photoUrl': null, 'role': 'Member'},
                (Samples.conversation()['participants'] as List).first,
              ],
              'unreadCount': 0,
              'lastMessageAt': null,
              'lastMessage': null,
              'updatedAt': '2026-04-12T10:00:00.000Z',
            },
            Samples.conversation(),
          ],
          'totalCount': 2,
        }));

    await _open(tester, const ChatListScreen());

    final names = [for (final tile in tester.widgetList<ListTile>(find.byType(ListTile))) (tile.title! as Text).data];
    expect(names, ['Mona Ali', 'Sara Adel']);
    expect(find.text('Thanks coach!'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });
}

void _chatTests() {
  final messages = ApiEndpoints.messages(_chat);
  late List<Map<String, dynamic>> thread;

  setUp(() {
    // The server gives the newest first.
    thread = [
      _message('m2', kClientId, 'Thanks coach!', '2026-04-15T18:00:00.000Z'),
      _message('m1', kTrainerId, 'Great session today', '2026-04-15T17:00:00.000Z', read: true),
    ];
    t.adapter
      ..onGet(ApiEndpoints.conversations, respond: (_) => t.adapter.ok({'items': [Samples.conversation()]}))
      ..onGet(messages, respond: (_) => t.adapter.ok({'items': thread}))
      ..onPut('${ApiEndpoints.conversationById(_chat)}/read', respond: (_) => t.adapter.noContent());
  });

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tapAndSettle(tester, find.byIcon(Icons.send));
  }

  String typed(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('a chat reads from old to new under the client, and opening it marks it read', (tester) async {
    await _open(tester, const ChatScreen(conversationId: 'conv-1'));

    expect(find.widgetWithText(AppBar, 'Mona Ali'), findsOneWidget);
    expect(tester.getCenter(find.text('Great session today')).dy, lessThan(tester.getCenter(find.text('Thanks coach!')).dy));
    expect(tester.getCenter(find.text('Great session today')).dx, greaterThan(tester.getCenter(find.text('Thanks coach!')).dx),
        reason: "the coach's own words are on their side");
    expect(find.byIcon(Icons.done_all), findsOneWidget, reason: 'the client has read it');
    expect(t.sent('PUT', '/api/v1/communication/conversations/conv-1/read'), hasLength(1));
  });

  testWidgets('a message is sent as typed and shows once, with the field empty for the next one', (tester) async {
    t.adapter.onPost(messages, respond: (r) {
      thread.insert(0, _message('m3', kTrainerId, r.bodyAsMap!['content'] as String, '2026-12-20T10:00:00.000Z'));
      return t.adapter.created('m3');
    });
    await _open(tester, const ChatScreen(conversationId: 'conv-1'));

    await send(tester, '  See you Sunday ');

    expect(t.sent('POST', '/api/v1/communication/conversations/conv-1/messages').single.bodyAsMap, {'content': 'See you Sunday'});
    expect(find.text('See you Sunday'), findsOneWidget);
    expect(typed(tester), isEmpty);
  });

  testWidgets('a message that did not go comes back to the field, and an empty one is not sent', (tester) async {
    t.adapter.onPost(messages, respond: (_) => t.adapter.error(503));
    await _open(tester, const ChatScreen(conversationId: 'conv-1'));

    await send(tester, '   ');
    expect(t.sent('POST', messages), isEmpty);

    await send(tester, 'See you Sunday');
    expect(typed(tester), 'See you Sunday');
    expect(find.text('See you Sunday'), findsOneWidget, reason: 'only in the field, not among the messages');
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a message that went but could not be read back is not offered again', (tester) async {
    t.adapter.onPost(messages, respond: (_) => t.adapter.created('m3'));
    await _open(tester, const ChatScreen(conversationId: 'conv-1'));
    thread = [{'broken': true}];

    await send(tester, 'See you Sunday');

    expect(typed(tester), isEmpty, reason: 'back in the field, the coach would send it twice');
  });
}

void _broadcastTests() {
  setUp(() => t.adapter.onGet(ApiEndpoints.gymMembers(kGym), respond: (r) => t.adapter.ok({
        'items': r.q('trainerId') == kTrainerId
            ? [Samples.clientUser(), Samples.clientUser(id: 'client-2')]
            : [Samples.clientUser(id: 'someone-elses')],
      })));

  Future<void> write(WidgetTester tester) async {
    await _open(tester, const BroadcastScreen());
    await tester.enterText(find.byType(TextField), ' No sessions on Friday ');
  }

  testWidgets("a message to all clients goes to this coach's clients", (tester) async {
    t.adapter.onPost(ApiEndpoints.broadcast, respond: (_) => t.adapter.noContent());
    await write(tester);

    await tapAndSettle(tester, find.text('Send to All Clients'));

    expect(t.sent('POST', '/api/v1/communication/broadcast').single.bodyAsMap, {
      'gymId': kGymId,
      'senderId': kTrainerId,
      'content': 'No sessions on Friday',
      'recipientIds': ['client-1', 'client-2'],
    });
    expect(find.text('Message sent!'), findsOneWidget);
  });

  testWidgets('two quick taps send it once', (tester) async {
    t.adapter.onPost(ApiEndpoints.broadcast, respond: (_) => t.adapter.noContent());
    await write(tester);

    // Both taps land before the button is redrawn as busy.
    final sendToAll = tester.widget<AppButton>(find.byType(AppButton)).onPressed!;
    sendToAll();
    sendToAll();
    await tester.pumpAndSettle();

    expect(t.sent('POST', ApiEndpoints.broadcast), hasLength(1));
  });

  testWidgets('a message that did not go is never shown as sent, and stays in the field', (tester) async {
    t.adapter.onPost(ApiEndpoints.broadcast, respond: (_) => t.adapter.error(503));
    await write(tester);

    await tapAndSettle(tester, find.text('Send to All Clients'));

    expect(find.text('Message sent!'), findsNothing);
    expect(find.text(' No sessions on Friday '), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });
}
