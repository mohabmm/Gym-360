import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../helpers/member_screen.dart' show fillFields;
import 'member_app.dart';

/// A member in a basement gym, in the metro, or on a line whose data ran out.
final _line = find.text('مفيش نت. افتح الواي فاي أو الداتا.');
final _deadWifi = find.text('متوصّل بس النت مش شغال. جرّب شبكة تانية أو مكان إشارته أحسن.');

void main() {
  MemberApp.setUpPhone();
  group('opening the app', _openingTests);
  group('while it is open', _openTests);
}

void _openingTests() {
  memberTest('signed in, with no net: home opens, and says what is missing', (tester, app) async {
    await app.open(tester);
    app.net.network = false;
    await app.restart(tester);

    expect(app.at, AppRoutes.home);
    expect(_line, findsOneWidget);
  });

  // It stayed on a blank first screen for twenty seconds, until the request gave up.
  memberTest('signed in, on a Wi-Fi with no internet: home opens at once', (tester, app) async {
    await app.open(tester);
    app.net.internet = false;
    await app.restart(tester);

    expect(app.at, AppRoutes.home);
    expect(_deadWifi, findsOneWidget);
  });

  memberTest('signed out: the sign-in screen says it, a press says it too, and what was typed stays', (tester, app) async {
    app.net.network = false;
    await app.open(tester, signedIn: false);
    expect(_line, findsOneWidget);

    await fillFields(tester, {'البريد الإلكتروني': 'mona@gym.eg', 'كلمة المرور': 'secret-1'});
    await app.tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));

    expect(find.text('مفيش نت. جرّب تاني لما يرجع.'), findsOneWidget);
    expect(find.text('mona@gym.eg'), findsOneWidget);
  });

  memberTest('our server down is not called "no net"', (tester, app) async {
    await app.open(tester);
    app.net.server = false;
    await app.restart(tester);

    expect(find.textContaining('جيم 360 واقف دلوقتي'), findsOneWidget);
    expect(_line, findsNothing);
    expect(find.textContaining('من غير نت'), findsNothing, reason: 'the card of the kept plan');
    expect(find.text('دي آخر نسخة محفوظة من خطتك'), findsOneWidget);
  });
}

void _openTests() {
  memberTest('the net goes: what is on screen stays, with the line over it; it comes back: the line goes', (tester, app) async {
    await app.open(tester);
    await app.go(tester, AppRoutes.notifications);
    app.net.drop();
    await tester.pump(const Duration(seconds: 3));
    await MemberApp.settle(tester);
    expect(_line, findsOneWidget);
    expect(find.text('تذكير بالحصة'), findsOneWidget);

    final readsBefore = app.server.reads(ApiEndpoints.notifications);
    app.net.join();
    await MemberApp.settle(tester);
    expect(find.text('النت رجع.'), findsOneWidget);
    expect(app.server.reads(ApiEndpoints.notifications), greaterThan(readsBefore), reason: 'the page is read again by itself');

    await tester.pump(const Duration(seconds: 3));
    await MemberApp.settle(tester);
    expect(find.text('النت رجع.'), findsNothing);
  });

  for (final (name, cut, back) in <(String, void Function(TestNet), void Function(TestNet))>[
    ('no net', (net) => net.drop(), (net) => net.join()),
    ('a Wi-Fi with no internet', (net) => net.internet = false, (net) => net.internet = true),
  ]) {
    memberTest('confirming a session with $name says so soon and sends nothing; pressed again later it is sent once', (tester, app) async {
      final confirm = ApiEndpoints.sessionMemberConfirm('x5');
      await app.open(tester);
      cut(app.net);
      await app.tap(tester, find.text('تأكيد'));
      final toldWhy = find.text('مفيش نت. جرّب تاني لما يرجع.');
      for (var i = 0; i < 10 && toldWhy.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(toldWhy, findsOneWidget);
      expect(app.server.sent('POST', confirm), isEmpty);

      back(app.net);
      await tester.pump(NetMonitor.askAgainAfter);
      await MemberApp.settle(tester);
      await app.tap(tester, find.text('تأكيد'));
      expect(app.server.sent('POST', confirm), hasLength(1));
      await tester.pump(const Duration(seconds: 5));
    });
  }

  memberTest('the line stays while going from screen to screen', (tester, app) async {
    await app.open(tester);
    app.net.network = false;
    for (final page in [AppRoutes.progress, AppRoutes.more, AppRoutes.home]) {
      await app.go(tester, page);
      expect(_line, findsOneWidget, reason: page);
    }
  });
}
