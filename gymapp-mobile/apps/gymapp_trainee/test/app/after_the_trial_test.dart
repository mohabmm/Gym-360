import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../exercise_progress_fixtures.dart';
import 'member_app.dart';

void trialOf(MemberApp app, int total, {int left = 0}) {
  app.server.answers[ApiEndpoints.myPackages] = {
    'items': [
      {
        ...trialPackageJson(),
        'totalSessions': total,
        'remainingSessions': left,
        'status': left == 0 ? 'Exhausted' : 'Active',
      },
    ],
  };
  app.server.answers[ApiEndpoints.myExerciseProgress] = trialBoardJson();
}

/// The page that sells the first package: right numbers, right title, and the package on the
/// screen is the one the desk was told.
void main() {
  MemberApp.setUpPhone();

  memberTest('sessions the coach recorded without exercises count in "your trial in numbers"', (tester, app) async {
    trialOf(app, 5);
    await app.open(tester);
    await app.go(tester, AppRoutes.trialComplete);

    final summary = find.byKey(const Key('trial_summary'));
    expect(find.descendant(of: summary, matching: find.text('5')), findsOneWidget);
    expect(find.descendant(of: summary, matching: find.text('حصص')), findsOneWidget);
  });

  memberTest('with a free session still to come the page does not say the trial is over', (tester, app) async {
    trialOf(app, 4, left: 1);
    await app.open(tester);
    await app.go(tester, AppRoutes.trialComplete);

    expect(find.textContaining('خلصت التجربة'), findsNothing);
    expect(find.text('خطتك بعد التجربة'), findsOneWidget);
  });
  _requestSentTests();
}

void _requestSentTests() {
  group('after the request was sent', () {
    const twenty = Key('trial_package_t20');

    Future<void> openWithRequest(WidgetTester tester, MemberApp app) async {
      trialOf(app, 3);
      app.server.answers[ApiEndpoints.packageInterestMine] = {
        'pending': true,
        'createdAt': '2026-12-20T10:00:00Z',
        'requestedSessions': 10,
        'requestedPackageName': '10 Sessions',
      };
      await app.open(tester);
      await app.go(tester, AppRoutes.trialComplete);
    }

    bool isPicked(WidgetTester tester, Key option) =>
        find.descendant(of: find.byKey(option), matching: find.byIcon(Icons.radio_button_checked)).evaluate().isNotEmpty;

    memberTest('another package pressed on the page can be sent, and the desk gets it', (tester, app) async {
      await openWithRequest(tester, app);
      expect(find.byKey(const Key('interest_send_change')), findsNothing);

      await app.tap(tester, find.byKey(twenty));
      await app.tap(tester, find.byKey(const Key('interest_send_change')));

      final sent = app.server.sent('POST', ApiEndpoints.packageInterest).single as Map;
      expect(sent['templateId'], 't20');
    });

    memberTest('once the change is in, the ring stands on what the desk has', (tester, app) async {
      await openWithRequest(tester, app);
      await app.tap(tester, find.byKey(twenty));
      // The desk's request ends on another package than the one just pressed.
      app.server.answers[ApiEndpoints.packageInterestMine] = {
        'pending': true,
        'requestedSessions': 10,
        'requestedPackageName': '10 Sessions',
        'createdAt': '2026-12-21T10:00:00Z',
      };

      await app.tap(tester, find.byKey(const Key('interest_send_change')));

      expect(isPicked(tester, const Key('trial_package_t10')), isTrue);
      expect(isPicked(tester, twenty), isFalse);
      expect(find.byKey(const Key('interest_send_change')), findsNothing);
    });
  });
}
