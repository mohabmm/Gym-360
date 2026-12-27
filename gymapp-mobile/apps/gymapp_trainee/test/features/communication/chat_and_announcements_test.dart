import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart' hide ChatScreen;
import 'package:gymapp_trainee/features/communication/presentation/screens/announcements_screen.dart';
import 'package:gymapp_trainee/features/communication/presentation/screens/chat_screen.dart';

import '../../helpers/member_screen.dart';

void main() {
  group('chat with the coach', _chatTests);
  group('announcements', _announcementTests);
}

// ── Chat ────────────────────────────────────────────────────────────────────────────────────

final _messagesPath = ApiEndpoints.messages(const ConversationId('c1'));
final _readPath = '${ApiEndpoints.conversationById(const ConversationId('c1'))}/read';

Map<String, dynamic> _message(String id, String sender, String content) => {
      'id': id,
      'conversationId': 'c1',
      'senderId': sender,
      'senderName': null,
      'senderPhotoUrl': null,
      'content': content,
      'mediaUrl': null,
      'mediaType': 'None',
      'isRead': false,
      'readAt': null,
      'sentAt': '2026-12-20T10:0$id:00Z',
    };

Map<String, dynamic> _conversation() => {
      'id': 'c1',
      'gymId': 'g1',
      'type': 'Direct',
      'participants': [
        {'userId': 'm1', 'name': 'منى', 'photoUrl': null, 'role': 'Trainee'},
        {'userId': 't1', 'name': 'كابتن عمر', 'photoUrl': null, 'role': 'Trainer'},
      ],
      'unreadCount': 3,
      'createdAt': '2026-12-01T10:00:00Z',
      'updatedAt': '2026-12-20T10:01:00Z',
      'lastMessageAt': '2026-12-20T10:01:00Z',
      'lastMessage': _message('1', 't1', 'مستنيك بكرة'),
    };

/// The chat with coach Omar. A sent message joins the ones the server keeps, unless it
/// [refuses] it; [failsToReload] makes the messages unreadable once one was sent.
class _Chat extends MemberScreen {
  final bool refuses;
  final bool failsToReload;
  final kept = [_message('1', 't1', 'مستنيك بكرة')];

  _Chat({this.refuses = false, this.failsToReload = false}) {
    Map<String, dynamic> page(List<dynamic> items) => {'items': items, 'page': 1, 'pageSize': 50, 'totalCount': items.length};
    server
      ..onGet(ApiEndpoints.conversations, respond: (_) => server.ok(page([_conversation()])))
      ..onGet(_messagesPath,
          respond: (_) => failsToReload && kept.length > 1 ? server.error(500) : server.ok(page(kept.reversed.toList())))
      ..onPut(_readPath, respond: (_) => server.noContent())
      ..onPost(_messagesPath, respond: (request) {
        if (refuses) return server.error(500);
        kept.add(_message('2', 'm1', request.bodyAsMap!['content'] as String));
        return server.created('2');
      });
  }

  Future<void> openWithCoach(WidgetTester tester) async {
    await open(tester, const ChatScreen());
    await tapAndSettle(tester, find.text('كابتن عمر'));
  }

  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tapAndSettle(tester, find.byIcon(Icons.send));
  }

  static String typed(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).controller!.text;
}

void _chatTests() {
  const notSent = 'تعذر إرسال الرسالة. يرجى المحاولة مرة أخرى.';

  testWidgets('the list names the coach, the last message and how many are unread', (tester) async {
    await _Chat().open(tester, const ChatScreen());

    for (final text in ['كابتن عمر', 'مستنيك بكرة', '3']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('opening the chat marks it read and a sent message stays under the coach\'s', (tester) async {
    final chat = _Chat();
    await chat.openWithCoach(tester);
    await chat.write(tester, ' تمام يا كابتن ');

    expect(chat.sent('PUT', _readPath), hasLength(1));
    expect(chat.sent('POST', _messagesPath), [
      {'content': 'تمام يا كابتن'},
    ]);
    expect(tester.getTopLeft(find.text('تمام يا كابتن')).dy, greaterThan(tester.getTopLeft(find.text('مستنيك بكرة')).dy));
    expect(_Chat.typed(tester), isEmpty);
  });

  testWidgets('a message that was not sent says so and goes back to the field', (tester) async {
    final chat = _Chat(refuses: true);
    await chat.openWithCoach(tester);
    await chat.write(tester, 'تمام');

    expect(find.text(notSent), findsOneWidget);
    expect(_Chat.typed(tester), 'تمام');
  });

  // The member sent the same message twice: it was called "not sent" when only the reload failed.
  testWidgets('a message that was sent is not called unsent when the chat could not be read again', (tester) async {
    final chat = _Chat(failsToReload: true);
    await chat.openWithCoach(tester);
    await chat.write(tester, 'تمام');

    expect(find.text(notSent), findsNothing);
    expect(_Chat.typed(tester), isEmpty);
  });
}

// ── Announcements ───────────────────────────────────────────────────────────────────────────

const _announcementsPath = '${ApiEndpoints.gyms}/g1/announcements';

Map<String, dynamic> _announcement(String category) => {
      'id': category,
      'gymId': 'g1',
      'title': 'مواعيد جديدة',
      'content': 'الجيم هيفتح ٨ الصبح',
      'imageUrl': null,
      'category': category,
      'targetAudience': 'All',
      'publishedAt': '2026-12-20T10:00:00Z',
      'scheduledAt': null,
      'createdBy': 'o1',
    };

void _announcementTests() {
  testWidgets('shows what the gym wrote, on which day, and its kind in Arabic', (tester) async {
    final app = MemberScreen();
    app.server.onGet(_announcementsPath,
        respond: (_) => app.server.ok({
              'items': [for (final c in ['General', 'Schedule', 'Offer', 'Maintenance']) _announcement(c)],
              'totalCount': 4,
            }));
    await app.open(tester, const AnnouncementsScreen());

    for (final text in ['مواعيد جديدة', 'الجيم هيفتح ٨ الصبح', '20/12/2026']) {
      expect(find.text(text), findsNWidgets(4), reason: text);
    }
    for (final kind in ['عام', 'الجدول', 'عرض', 'صيانة']) {
      expect(find.text(kind), findsOneWidget, reason: kind);
    }
  });

  testWidgets('when they cannot be loaded says so in Arabic instead of "no announcements"', (tester) async {
    final app = MemberScreen();
    app.server.onGet(_announcementsPath, respond: (_) => app.server.error(400, message: 'Gym id is not valid.'));
    await app.open(tester, const AnnouncementsScreen());

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text('لا توجد إعلانات'), findsNothing);
  });
}
