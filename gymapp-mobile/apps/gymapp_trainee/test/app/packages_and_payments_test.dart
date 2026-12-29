import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../integration/helpers/mock_http_adapter.dart';
import 'languages.dart';
import 'member_app.dart';

/// What the member paid for, in the whole app: nothing of it is missing without a word.
void main() {
  MemberApp.setUpPhone();
  group('packages that did not load', _notLoadedTests);
  group('a member of many years', _longHistoryTests);
  group('a member who bought the next package', _renewedTests);
  group('a finished package', _finishedTests);
  group('a package whose rest the desk cancelled', _cancelledTests);
}

void _notLoadedTests() {
  memberTestInBothLanguages('are not told as "no coach yet" to a paid member', given: (app) {
    app.server.breakDown();
  }, (tester, app, isArabic) async {
    expect(find.textContaining(isArabic ? 'أول ما الاستقبال يحدد مدربك' : 'Once the desk sets your coach'), findsNothing);
    expect(find.textContaining(isArabic ? 'رصيد حصصك مش ظاهر دلوقتي' : "Your sessions balance isn't showing"), findsOneWidget);
  });

  memberTestInBothLanguages('are said to be missing on "My sessions", and can be asked for again', given: (app) {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    app.server.refuse(ApiEndpoints.myPackages, 500);
  }, (tester, app, isArabic) async {
    await app.go(tester, AppRoutes.schedule);
    final says = find.text(isArabic ? 'ماقدرناش نحمّل باقاتك' : "Couldn't load your packages");
    expect(says, findsOneWidget);
    expectOneLanguage(tester, app);

    app.server.recover(ApiEndpoints.myPackages);
    await app.tap(tester, find.text(isArabic ? 'إعادة المحاولة' : 'Retry'));

    expect(says, findsNothing);
    expect(find.byKey(Key('package_left_${runningPackageJson()['id']}')), findsOneWidget);
  });

  memberTest('do not lock the goal of a paid member and offer them a package again', (tester, app) async {
    app.server.answers[ApiEndpoints.progressJourney] = {
      ...journeyJson(),
      'goal': {
        'goal': 'LoseFat',
        'eventType': 'Summer',
        'eventDate': DateTime.now().add(const Duration(days: 70)).toIso8601String().split('T').first,
      },
    };
    app.server.answers[ApiEndpoints.featureFlagsMe] = flags({
      for (final key in [...everyFlag, FeatureFlagKeys.ptGoalRoadmap]) key: true,
    });
    app.server.refuse(ApiEndpoints.myPackages, 500);
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.progress);

    expect(find.byKey(const Key('goal_roadmap_card')), findsOneWidget);
    expect(find.byKey(const Key('roadmap_cta')), findsNothing);
  });
}

/// The server's page of [all]: as many as the app asked for, never more than 50.
Map<String, dynamic> Function(RecordedRequest) _paged(List<Map<String, dynamic>> all) => (request) {
      final size = (int.tryParse(request.q('pageSize') ?? '') ?? 20).clamp(1, 50);
      final page = int.tryParse(request.q('page') ?? '') ?? 1;
      return {
        'items': all.skip((page - 1) * size).take(size).toList(),
        'page': page,
        'pageSize': size,
        'totalCount': all.length,
        'totalPages': (all.length / size).ceil(),
      };
    };

void _longHistoryTests() {
  memberTest('sees every payment, back to the first', (tester, app) async {
    app.server.answers[ApiEndpoints.myPayments] = _paged([
      for (var i = 0; i < 60; i++) paymentJson(id: 'pay-$i'),
      {...paymentJson(id: 'first'), 'purpose': 'Membership'},
    ]);
    await app.open(tester);
    await app.go(tester, AppRoutes.membership);

    await tester.scrollUntilVisible(find.text('اشتراك العضوية'), 500, scrollable: find.byType(Scrollable).last);

    expect(find.text('اشتراك العضوية'), findsOneWidget);
  });

  memberTest('renews with the coach of the last package, not of one from years ago', (tester, app) async {
    // The server sends finished packages oldest first.
    app.server.answers[ApiEndpoints.myPackages] = _paged([
      for (var i = 0; i < 24; i++)
        {
          ...finishedPackagesJson().first,
          'id': 'pkg-$i',
          'trainerName': i == 23 ? 'Bassem' : 'Omar',
          'assignedAt': DateTime.utc(2024, 1 + i).toIso8601String(),
        },
    ]);
    await app.open(tester, language: 'en');
    await app.go(tester, AppRoutes.membership);

    expect(find.text('Renew with Coach Bassem'), findsOneWidget);
  });
}

void _renewedTests() {
  for (final screen in [AppRoutes.membership, AppRoutes.schedule]) {
    memberTest('is not asked to renew the old one on $screen', (tester, app) async {
      app.server.answers
        ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
        ..[ApiEndpoints.myPackages] = {
          'items': [
            {...runningPackageJson(), 'id': 'old', 'remainingSessions': 1},
            {...runningPackageJson(), 'id': 'new', 'remainingSessions': 10},
          ],
        };
      await app.open(tester);

      await app.go(tester, screen);

      expect(find.text('باقي 10 من 10 حصص'), findsOneWidget);
      expect(find.byType(InterestButton), findsNothing);
    });
  }
}

void _finishedTests() {
  memberTest('leaves the member their sessions: they are not told that no coach was ever set', (tester, app) async {
    app.server.answers
      ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
      ..[ApiEndpoints.myPackages] = (RecordedRequest request) => {
            'items': request.q('status') == 'All' ? finishedPackagesJson() : <dynamic>[],
          };
    await app.open(tester);

    await app.go(tester, AppRoutes.schedule);

    expect(find.byKey(const Key('session_card_s3')), findsOneWidget);
    expect(find.text('لسه مفيش مدرب معاك'), findsNothing);
  });

  memberTest('and a request already sent: the packages page has the one the member asked for ticked', (tester, app) async {
    app.server.answers
      ..[ApiEndpoints.myPackages] = {'items': finishedPackagesJson()}
      ..[ApiEndpoints.packageInterestMine] = {'pending': true, 'requestedPackageName': '10 Sessions', 'requestedSessions': 10};
    await app.open(tester);

    await app.go(tester, AppRoutes.trialComplete);

    final ticked = [
      for (final option in tester.widgetList<GymPackageOption>(find.byType(GymPackageOption)))
        if (option.selected) option.template.id,
    ];
    expect(ticked, ['t10']);
  });

  memberTestInBothLanguages('that ran out of time with sessions left says so, not that they were all used', given: (app) {
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'status': 'Expired', 'remainingSessions': 5},
      ],
    };
  }, (tester, app, isArabic) async {
    await app.go(tester, AppRoutes.membership);

    expect(find.text(isArabic ? 'مدتها انتهت' : 'Expired'), findsOneWidget);
    expect(find.text(isArabic ? 'خلصت' : 'Finished'), findsNothing);
    expectOneLanguage(tester, app);
  });
}

/// Sold 10, trained 3, then the desk cancelled the other 7.
Map<String, dynamic> _cancelledJson({int taken = 3}) => {
      ...runningPackageJson(),
      'id': 'cancelled',
      'status': 'Cancelled',
      'remainingSessions': 0,
      'cancelledSessions': 10 - taken,
      'cancelledAt': DateTime(DateTime.now().year, 12, 29).toIso8601String(),
    };

void _cancelledTests() {
  memberTestInBothLanguages('stays on the packages page with what was cancelled, and is not renewed', given: (app) {
    app.server.answers
      ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
      ..[ApiEndpoints.myPackages] = {'items': [_cancelledJson()]};
  }, (tester, app, isArabic) async {
    await app.go(tester, AppRoutes.membership);

    final line = find.byKey(const Key('package_cancelled_cancelled'));
    expect(tester.widget<Text>(line).data, contains(isArabic ? 'اتلغى الباقي · 7 حصص' : 'The rest was cancelled · 7 sessions'));
    expect(tester.widget<Text>(line).data, contains(isArabic ? 'اللي اتاخد محسوب: 3 حصص' : 'Taken and counted: 3'));
    expect(find.text(isArabic ? 'خلصت' : 'Finished'), findsNothing);
    expect(find.byType(InterestButton), findsNothing);
    expectOneLanguage(tester, app);
  });

  memberTestInBothLanguages('is said on the home, not that the sessions are finished', given: (app) {
    app.server.answers
      ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
      ..[ApiEndpoints.myPackages] = {'items': [_cancelledJson()]};
  }, (tester, app, isArabic) async {
    expect(find.text(isArabic ? 'الباقي من باقتك اتلغى' : 'The rest of your package was cancelled'), findsOneWidget);
    expectOneLanguage(tester, app);
  });

  memberTest('before the first session does not hide the package bought after it', (tester, app) async {
    app.server.answers
      ..[ApiEndpoints.featureFlagsMe] = ptGymFlags()
      ..[ApiEndpoints.myPackages] = {'items': [_cancelledJson(taken: 0), runningPackageJson()]};
    await app.open(tester);

    expect(find.text('الباقي من باقتك اتلغى'), findsNothing);
    await app.go(tester, AppRoutes.membership);
    expect(find.byKey(const Key('package_cancelled_cancelled')), findsOneWidget);
    expect(find.textContaining('اللي اتاخد محسوب'), findsNothing);
  });

  memberTestInBothLanguages('shows the money the desk gave back as money back', given: (app) {
    app.server.answers[ApiEndpoints.myPayments] = {
      'items': [
        {...paymentJson(id: 'back'), 'amount': -1400.0},
      ],
    };
  }, (tester, app, isArabic) async {
    await app.go(tester, AppRoutes.membership);
    final row = find.text(isArabic ? 'فلوس رجعت لك' : 'Given back to you');
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).last);

    expect(row, findsOneWidget);
    expect(find.textContaining('-1'), findsNothing);
  });
}
