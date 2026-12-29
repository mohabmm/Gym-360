import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainee/features/communication/presentation/screens/notifications_screen.dart';

import '../../integration/helpers/let_network_answer.dart';
import '../../integration/helpers/mock_http_adapter.dart';
import '../../integration/helpers/test_api_client.dart';
import '../../phone/phone_harness.dart';

/// The member's notifications inbox over a server holding one notification.
class _Inbox {
  final api = buildTestApiClient();

  _Inbox({String type = 'PackageLow', Map<String, dynamic>? data, bool isRead = false, String bodyAr = ''}) {
    final server = api.adapter;
    server
      ..onGet(ApiEndpoints.notifications,
          respond: (_) => server.ok([
                {
                  'id': 'n1',
                  'userId': 'm1',
                  'title': 'Two sessions left',
                  'titleAr': 'باقيلك حصتين',
                  'body': 'Renew with your coach',
                  'bodyAr': bodyAr,
                  'type': type,
                  'data': data,
                  'isRead': isRead,
                  'createdAt': '2026-12-26T10:00:00Z',
                },
              ]))
      ..onPut(ApiEndpoints.notificationMarkRead(const NotificationId('n1')), respond: (_) => server.noContent())
      ..onPut(ApiEndpoints.notificationsReadAll, respond: (_) => server.noContent());
  }

  List<RecordedRequest> get reads => api.adapter.recorded.where((r) => r.method == 'PUT').toList();

  int get loads => api.adapter.recorded.where((r) => r.path == ApiEndpoints.notifications).length;

  Future<void> open(WidgetTester tester) async {
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, __) => const NotificationsScreen())],
      errorBuilder: (_, state) => Scaffold(body: Text('went to ${state.uri}')),
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authProvider.overrideWith(SignedInMember.new),
        apiClientProvider.overrideWithValue(api.apiClient),
        incomingNotificationProvider.overrideWith((ref) => const Stream.empty()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ));
    await letNetworkAnswer(tester);
  }
}

void main() {
  testWidgets('a notice is read to its last word, and the one about a new password opens the settings', (tester) async {
    const text = 'الاستقبال عمل لك كلمة مرور جديدة يوم 28/12/2026 الساعة 11:37 م. تغييرها متاح في أي وقت من الإعدادات. '
        'ولو مش إنت اللي طلبتها، الاستقبال موجود.';
    await _Inbox(type: 'Account', data: {'type': 'new_password', 'route': '/more/settings'}, bodyAr: text).open(tester);

    expect(tester.renderObject<RenderParagraph>(find.text(text)).didExceedMaxLines, isFalse, reason: 'cut in the middle');

    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
    expect(find.text('went to /more/settings'), findsOneWidget);
  });

  testWidgets('a notification reads in Arabic, and in the server\'s words where no Arabic was sent', (tester) async {
    await _Inbox().open(tester);

    expect(find.text('باقيلك حصتين'), findsOneWidget);
    expect(find.text('Renew with your coach'), findsOneWidget);
  });

  testWidgets('a tap marks it read on the server and opens the screen it is about', (tester) async {
    final inbox = _Inbox();
    await inbox.open(tester);

    await tester.tap(find.text('باقيلك حصتين'));
    await letNetworkAnswer(tester);

    expect(inbox.reads.single.path, ApiEndpoints.notificationMarkRead(const NotificationId('n1')));
    expect(find.text('went to /more/membership'), findsOneWidget);
  });

  for (final (type, data, screen) in const [
    ('SessionReminder', null, '/schedule'),
    ('Message', null, '/more/chat'),
    ('General', {'route': '/plan'}, '/plan'),
    ('PackageLow', {'route': '/progress'}, '/progress'),
  ]) {
    testWidgets('$type with data $data opens $screen', (tester) async {
      await _Inbox(type: type, data: data, isRead: true).open(tester);

      await tester.tap(find.text('باقيلك حصتين'));
      await letNetworkAnswer(tester);

      expect(find.text('went to $screen'), findsOneWidget);
    });
  }

  testWidgets('one already read is not sent as read again', (tester) async {
    final inbox = _Inbox(isRead: true);
    await inbox.open(tester);

    await tester.tap(find.text('باقيلك حصتين'));
    await letNetworkAnswer(tester);

    expect(inbox.reads, isEmpty);
  });

  testWidgets('"mark all read" tells the server and loads the list again', (tester) async {
    final inbox = _Inbox();
    await inbox.open(tester);

    await tester.tap(find.text('تعليم الكل كمقروء'));
    await letNetworkAnswer(tester);

    expect(inbox.reads.single.path, ApiEndpoints.notificationsReadAll);
    expect(inbox.loads, 2);
  });
}
