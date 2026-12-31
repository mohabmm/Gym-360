import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../helpers/desk_app.dart';
import '../helpers/desk_jobs.dart';
import '../integration/helpers/test_api_client.dart';

/// The desk with a queue in front of it and no net.
final _line = find.text('مفيش نت. افتح الواي فاي أو الداتا.');

Future<void> _keepProfile() => Hive.box<dynamic>(StorageKeys.userBox).put(StorageKeys.cachedUser, {
      'id': kDeskId,
      'email': 'desk@gym.eg',
      'firstName': 'هبة',
      'lastName': 'علي',
      'role': 'GymStaff',
      'gymId': kGymId,
    });

void main() {
  useDeskPhone();
  group('opening the desk', _openingTests);
  group('while it is open', _openTests);
}

void _openingTests() {
  for (final (name, cut) in [
    ('no net', (DeskApp app) => app.net.network = false),
    ('a Wi-Fi with no internet', (DeskApp app) => app.net.internet = false),
  ]) {
    testWidgets('signed in, with $name: the desk opens at once and says it', (tester) async {
      await _keepProfile();
      final app = DeskApp(tester);
      cut(app);
      await app.open();

      expect(app.address, RoutePaths.dashboard);
      expect(find.textContaining(RegExp('مفيش نت|النت مش شغال')), findsWidgets);
      await app.close();
    });
  }

  testWidgets('signed out: a press on sign in says there is no net, and what was typed stays', (tester) async {
    final app = DeskApp(tester)..signedIn = false;
    app.net.network = false;
    await app.open();
    expect(_line, findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'desk@gym.eg');
    await tester.enterText(find.byType(TextFormField).at(1), 'Secret 1');
    await app.tapText('تسجيل الدخول');
    expect(find.text('desk@gym.eg'), findsOneWidget);

    expect(find.text('مفيش نت. جرّب تاني لما يرجع.'), findsOneWidget);
    await app.close();
  });
}

void _openTests() {
  testWidgets('the net goes and comes back: the numbers stay, then are read again without waiting a minute', (tester) async {
    final app = DeskApp(tester);
    await app.open();
    app.net.drop();
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(_line, findsOneWidget);
    expect(find.text('مهتمون بالباقات').hitTestable(), findsOneWidget, reason: 'the page under the line');

    app.server.api.adapter.recorded.clear();
    app.net.join();
    await settle(tester);
    expect(app.server.reads, isNotEmpty);
    expect(_line, findsNothing);
    await app.close();
  });

  testWidgets('a new coach with no net is not sent, the desk is told, what was typed stays, and one press sends it later', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open(RoutePaths.addTrainer);
    await fillForm(tester, ['عمر', 'علي', '01012345678', 'omar@mail.eg']);
    app.net.internet = false;
    await app.tap(find.byType(AppButton));
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);

    expect(find.text('مفيش نت. جرّب تاني لما يرجع.'), findsOneWidget);
    expect(find.text('omar@mail.eg'), findsOneWidget);
    expect(app.server.writes, isEmpty);

    app.net.internet = true;
    await tester.pump(NetMonitor.askAgainAfter);
    await settle(tester);
    await app.tap(find.byType(AppButton));
    expect(app.server.writes, ['POST ${ApiEndpoints.identityStaffCreateTrainer}']);
    await app.close();
  });

  testWidgets('our server down is not called "no net"', (tester) async {
    await _keepProfile();
    final app = DeskApp(tester)..net.server = false;
    await app.open();

    expect(find.textContaining('جيم 360 واقف دلوقتي'), findsOneWidget);
    expect(_line, findsNothing);
    await app.close();
  });
}
