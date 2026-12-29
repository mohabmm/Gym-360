import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/communication/presentation/screens/notifications_screen.dart';
import 'package:gymapp_trainer/features/communication/presentation/widgets/notification_bell.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// The coach's notifications: a client running out of sessions, a disputed session, a new client.
late TestApiClient t;

/// What the server has, unread until marked.
late Set<String> _read;
late List<Map<String, dynamic>> Function() _inbox;

/// A notice of the server: its number and [about] it, its type and title at least.
Map<String, dynamic> _alert(String id, Map<String, Object> about) => {
      'id': id,
      'userId': kTrainerId,
      'gymId': kGymId,
      'body': 'تفاصيل $id',
      'data': const <String, String>{},
      'isRead': _read.contains(id),
      'createdAt': '2026-12-20T10:00:00',
      ...about,
    };

List<Map<String, dynamic>> _twoAlerts() => [
      _alert('low', {'type': 'PackageLow', 'title': 'باقي حصة واحدة لمنى', 'data': {'memberId': 'mona'}}),
      _alert('news', {'type': 'Announcement', 'title': 'الجيم إجازة بكرة'}),
    ];

Future<void> _open(WidgetTester tester) async {
  final container = (await tester.runAsync(() => signedInCoach(t)))!;
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const Scaffold(body: NotificationBell())),
        GoRoute(path: '/more/notifications', builder: (_, __) => const NotificationsScreen()),
        GoRoute(path: '/more/settings', builder: (_, __) => const Scaffold(body: Text('settings'))),
        GoRoute(path: '/clients/:id', builder: (_, state) => Scaffold(body: Text('client ${state.pathParameters['id']}'))),
      ]),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _openInbox(WidgetTester tester) async {
  await _open(tester);
  await tapAndSettle(tester, find.byIcon(Icons.notifications_outlined).first);
}

void main() {
  setUp(() {
    t = buildTestApiClient();
    _read = {};
    _inbox = _twoAlerts;
    t.adapter
      ..onGet(ApiEndpoints.notifications, respond: (_) => t.adapter.ok({'items': _inbox()}))
      ..onGet(ApiEndpoints.notificationsUnreadCount, respond: (_) => t.adapter.ok({'unreadNotifications': 2 - _read.length}))
      ..onPut(ApiEndpoints.notificationsReadAll, respond: (_) {
        _read = {'low', 'news'};
        return t.adapter.noContent();
      });
    for (final id in ['low', 'news']) {
      t.adapter.onPut(ApiEndpoints.notificationMarkRead(NotificationId(id)), respond: (_) {
        _read.add(id);
        return t.adapter.noContent();
      });
    }
  });

  testWidgets('a notice is read to its last word, and the one about a new password opens the settings', (tester) async {
    const text = 'الاستقبال عمل لك كلمة مرور جديدة يوم 28/12/2026 الساعة 11:37 م. تغييرها متاح في أي وقت من الإعدادات. '
        'ولو مش إنت اللي طلبتها، الاستقبال موجود.';
    _inbox = () => [
          _alert('news', {'type': 'Account', 'title': 'كلمة مرور جديدة', 'body': text, 'data': {'type': 'new_password', 'route': '/more/settings'}}),
        ];
    await _openInbox(tester);
    expect(tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines, isFalse, reason: 'cut in the middle');

    await tapAndSettle(tester, find.text(text));
    expect(find.text('settings'), findsOneWidget);
  });

  // "Written on the session" sent him looking: the words themselves are what he needs before the next session.
  testWidgets("a member's note is read in the notice itself", (tester) async {
    _inbox = () => [
          _alert('news', {
            'type': 'MemberNews',
            'title': 'ملاحظة من منى بعد الحصة',
            'data': {'type': 'session_note', 'memberId': 'mona', 'sessionId': 's-1', 'note': 'ركبتي وجعتني'},
          }),
        ];
    await _openInbox(tester);
    expect(find.text('«ركبتي وجعتني»'), findsOneWidget);
  });

  testWidgets('the bell counts what is not read yet', (tester) async {
    await _open(tester);

    expect(find.text('2'), findsOneWidget);
  });
  _tappedTests();

  testWidgets('alerts that cannot load are never shown as "no notifications"', (tester) async {
    t = buildTestApiClient();
    await _openInbox(tester);

    expect(find.text('لا توجد إشعارات'), findsNothing);
    expect(find.byType(AppErrorWidget), findsOneWidget);
  });
}

void _tappedTests() {
  testWidgets('tapping an alert about a client opens that client and marks it read', (tester) async {
    await _openInbox(tester);

    await tapAndSettle(tester, find.text('باقي حصة واحدة لمنى'));

    expect(find.text('client mona'), findsOneWidget);
    expect(_read, {'low'});
  });

  testWidgets('an alert about no client is only marked read', (tester) async {
    await _openInbox(tester);

    await tapAndSettle(tester, find.text('الجيم إجازة بكرة'));

    expect(find.text('باقي حصة واحدة لمنى'), findsOneWidget, reason: 'still on the list');
    expect(_read, {'news'});
  });

  testWidgets('"mark all read" leaves the bell with nothing to count', (tester) async {
    await _openInbox(tester);

    await tapAndSettle(tester, find.text('تعليم الكل كمقروء'));
    final router = GoRouter.of(tester.element(find.byType(NotificationsScreen)))..pop();
    await tester.pumpAndSettle();

    expect(_read, {'low', 'news'});
    expect(router.canPop(), isFalse);
    expect(find.text('2'), findsNothing);
  });
}
