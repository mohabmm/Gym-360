import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/desk_refresh.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/desk_jobs.dart' show settle;
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart' show kDeskId;

Map<String, dynamic> _notice(String id, Map<String, String> data, {bool isRead = false}) => {
      'id': id,
      'userId': kDeskId,
      'title': 'Title $id',
      'titleAr': 'عنوان $id',
      'body': 'Body',
      'bodyAr': 'نص',
      'type': 'General',
      'data': data,
      'isRead': isRead,
      'createdAt': '2026-12-20T17:00:00Z',
    };

/// What each notice to the desk is about, and the page that shows it.
const _places = <(Map<String, String>, String)>[
  ({'type': 'package_interest', 'memberId': kMemberId}, RoutePaths.ptInterests),
  ({'type': 'session_disputed', 'memberId': kMemberId}, RoutePaths.ptReview),
  ({'type': 'trial_finished', 'memberId': kMemberId}, RoutePaths.ptTrials),
  ({'type': 'package_finished', 'memberId': kMemberId}, RoutePaths.ptFinished),
  ({'type': 'success_story_review', 'storyId': 'story-1'}, RoutePaths.moderateStories),
  ({'type': 'account_deleted', 'memberId': kMemberId}, '/members/$kMemberId'),
  ({'type': 'renewal_1', 'memberId': kMemberId}, '/members/$kMemberId'),
];

extension on DeskApp {
  int reads(String path) => server.api.adapter.recorded.where((r) => r.method == 'GET' && r.path == path).length;

  void has(List<Map<String, dynamic>> notices) {
    final api = server.api.adapter;
    final fresh = notices.where((n) => n['isRead'] == false).length;
    api
      ..instead(ApiEndpoints.notifications).get({'items': notices})
      ..instead(ApiEndpoints.notificationsUnreadCount).get({'unreadNotifications': fresh});
  }
}

/// D-31: the server wrote the desk a notice for each request to buy and each disputed session, and the
/// desk app had no page that showed them. X-16: tapping one on the phone opened the home page.
void main() {
  useDeskPhone();

  testWidgets('the bell on the home page says how many notices are new and opens them', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    app.has([_notice('n1', _places.first.$1), _notice('n2', const {}, isRead: true)]);
    await tester.pump(DeskStaysFresh.everyMinute);
    await settle(tester);
    expect(find.descendant(of: find.byKey(const ValueKey('notices-bell')), matching: find.text('1')), findsOneWidget);

    await app.tap(find.byKey(const ValueKey('notices-bell')));

    expect(app.address, RoutePaths.notices);
    expect(find.text('عنوان n1'), findsOneWidget);
    expect(find.byKey(const ValueKey('new-n1')), findsOneWidget);
    expect(find.byKey(const ValueKey('new-n2')), findsNothing);
    await app.close();
  });
  _openedTests();

  testWidgets('a notice that comes while the app is open is not opened by itself, and the lists are read again', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    final before = app.reads(ApiEndpoints.packageInterest);

    app.pushes.arrive(_places.first.$1);
    await settle(tester);

    expect(app.address, RoutePaths.dashboard);
    expect(app.reads(ApiEndpoints.packageInterest), greaterThan(before));
    await app.close();
  });

  // D-25.
  testWidgets('going back to the home page reads its numbers again', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    await app.push(RoutePaths.members);
    await tester.pump(const Duration(seconds: 5));
    final before = app.reads(ApiEndpoints.packageInterest);

    await app.back();

    expect(app.reads(ApiEndpoints.packageInterest), greaterThan(before));
    await app.close();
  });

  testWidgets('all of them are marked as read at once', (tester) async {
    final app = DeskApp(tester)..server.acceptsPut(ApiEndpoints.notificationsReadAll);
    await app.start();
    app.has([_notice('n1', _places.first.$1)]);
    await app.push(RoutePaths.notices);

    await app.tapText('قريت الكل');

    expect(app.sent('PUT', ApiEndpoints.notificationsReadAll), hasLength(1));
    await app.close();
  });
}

void _openedTests() {
  for (final (data, page) in _places) {
    testWidgets('a "${data['type']}" notice opens $page, from the list and from the phone', (tester) async {
      final app = DeskApp(tester, role: 'owner')..server.acceptsPut(ApiEndpoints.notificationMarkRead(const NotificationId('n1')));
      await app.start();
      app.has([_notice('n1', data)]);
      await app.push(RoutePaths.notices);

      await app.tap(find.byKey(const ValueKey('notice-n1')));

      expect(app.address, page);
      expect(app.sent('PUT', ApiEndpoints.notificationMarkRead(const NotificationId('n1'))), hasLength(1));

      await app.go(RoutePaths.dashboard);
      app.pushes.tapNotice(data);
      await settle(tester);
      expect(app.address, page);
      await app.close();
    });
  }

  testWidgets('a notice about a page this gym does not have opens the member instead', (tester) async {
    final app = DeskApp(tester, features: {FeatureFlagKeys.ptPackages});
    await app.start();
    app.pushes.tapNotice(_places.first.$1);
    await settle(tester);
    expect(app.address, '/members/$kMemberId');
    await app.close();
  });

  testWidgets('a story to review leaves reception where it is: only the owner and the manager review stories', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.members);
    app.pushes.tapNotice(const {'type': 'success_story_review', 'storyId': 'story-1'});
    await settle(tester);
    expect(app.address, RoutePaths.members);
    await app.close();
  });
}
