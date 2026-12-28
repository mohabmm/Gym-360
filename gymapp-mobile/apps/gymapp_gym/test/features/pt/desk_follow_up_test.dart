import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/not_converted_trials_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/package_interests_screen.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_desk_home.dart';

import '../../helpers/desk_server.dart';

/// The desk's daily follow-up lists, read from the API's own JSON.
Map<String, dynamic> _leadJson({String id = 'lead-1', String name = 'منى علي', String? phone = '+201001234567'}) => {
      'id': id,
      'memberId': 'm-1',
      'memberName': name,
      'memberPhone': phone,
      'trainerId': 't-1',
      'trainerName': 'عمر',
      'source': 'Renewal',
      'requestedSessions': 12,
      'state': 'pending',
      'createdAt': '2026-12-26T18:30:00',
    };

Map<String, dynamic> _trialJson({String name = 'سارة عادل', int days = 0, bool closed = false}) => {
      'packageId': 'p-1',
      'memberId': 'm-2',
      'memberName': name,
      'trainerName': 'عمر',
      'finishedAt': '2026-12-20T10:00:00',
      'daysSinceFinished': days,
      'conversionWindowClosed': closed,
    };

const _numbers = {
  'totals': {'activeTrials': 3, 'notConvertedTrials': 2, 'newPaidPackages': 4, 'renewals': 5},
  'coaches': <Object>[],
};

final _dismiss = ApiEndpoints.packageInterestDismiss('lead-1');

void main() {
  _homeTests();
  _interestTests();
  _trialTests();
}

void _homeTests() {
  DeskServer server() => DeskServer()
    ..answersGet(ApiEndpoints.packageInterest, [_leadJson(), _leadJson(id: 'lead-2')])
    ..answersGet(ApiEndpoints.trialsNotConverted, [for (var i = 0; i < 3; i++) _trialJson()])
    ..answersGet(ApiEndpoints.sessionsForReview, const <Object>[])
    ..answersGet(ApiEndpoints.ptDashboard, _numbers);

  testWidgets('each follow-up shows how many people wait, and nothing where nobody does', (tester) async {
    await server().open(tester, const PtDeskHome());

    expect(find.text('2'), findsOneWidget, reason: 'asked for a package');
    expect(find.text('3'), findsOneWidget, reason: 'finished the trial');
    expect(find.text('0'), findsNothing, reason: 'no disputed sessions');
  });

  const opens = {'مهتمون بالباقات': '/pt/interests', 'أنهوا التجربة ولم يشتركوا': '/pt/trials', 'حصص للمراجعة': '/pt/review'};
  for (final MapEntry(key: tile, value: page) in opens.entries) {
    testWidgets('"$tile" opens its own list', (tester) async {
      await server().open(tester, const PtDeskHome());
      await tester.tap(find.text(tile));
      await tester.pumpAndSettle();
      expect(find.text('opened $page'), findsOneWidget);
    });
  }

  for (final (role, mayRead) in const [('receptionist', false), ('manager', true), ('owner', true)]) {
    testWidgets("the owner's numbers on the home screen of a $role: $mayRead", (tester) async {
      final desk = server();
      await desk.open(tester, const PtDeskHome(), role: role);
      expect(desk.reads.contains(ApiEndpoints.ptDashboard), mayRead);
    });
  }

  for (final (who, role, sellsPackages) in const [('a role that may not sell', 'unknown', true), ('a gym that sells no packages', 'owner', false)]) {
    testWidgets('$who has no "assign a trial or package"', (tester) async {
      await server().open(tester, const PtDeskHome(), role: role, flags: {FeatureFlagKeys.ptPackages: sellsPackages});
      expect(find.text('الرئيسية'), findsOneWidget);
      expect(find.text('تعيين تجربة أو باقة'), findsNothing);
    });
  }

  testWidgets('a gym without these lists sees no empty "to follow up" heading and asks for nothing', (tester) async {
    final desk = server();
    await desk.open(tester, const PtDeskHome(), flags: const {
      FeatureFlagKeys.ptPackages: false,
      FeatureFlagKeys.ptPackageInterest: false,
      FeatureFlagKeys.ptTrialEndAlerts: false,
      FeatureFlagKeys.ptDualSessionLogging: false,
    });

    expect(find.text('للمتابعة اليوم'), findsNothing);
    expect(desk.reads, isEmpty);
  });
}

void _interestTests() {
  testWidgets('a request says who, what they want and why; closing it takes it off the list', (tester) async {
    final server = DeskServer()..accepts(_dismiss);
    var waiting = [_leadJson()];
    server.api.adapter.onGet(ApiEndpoints.packageInterest, respond: (_) => server.api.adapter.ok(waiting));
    await server.open(tester, const PackageInterestsScreen());
    expect(find.text('منى علي'), findsOneWidget);
    expect(find.textContaining('تجديد · عايز 12 حصة'), findsOneWidget);

    waiting = [];
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إغلاق الطلب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-close-lead')));
    await tester.pumpAndSettle();

    expect(server.writes, ['POST $_dismiss']);
    expect(find.text('لا طلبات جديدة'), findsOneWidget);
  });

  testWidgets('a request that could not be closed stays, and the desk is told', (tester) async {
    final server = DeskServer()
      ..answersGet(ApiEndpoints.packageInterest, [_leadJson()])
      ..refusesPost(_dismiss, 500, 'ERROR');
    await server.open(tester, const PackageInterestsScreen());

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إغلاق الطلب'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-close-lead')));
    await tester.pumpAndSettle();

    expect(find.text('تعذّر الإغلاق، حاول مرة أخرى'), findsOneWidget);
    expect(find.text('منى علي'), findsOneWidget);
  });

  testWidgets('no name and no phone: a plain word, and no call button that calls nobody', (tester) async {
    final server = DeskServer()..answersGet(ApiEndpoints.packageInterest, [_leadJson(name: '', phone: null)]);
    await server.open(tester, const PackageInterestsScreen());

    expect(find.text('متدرب'), findsOneWidget);
    expect(find.text('اتصال'), findsNothing);
    await tester.tap(find.text('متدرب'));
    await tester.pumpAndSettle();
    expect(find.text('opened /members/m-1'), findsOneWidget);
  });
}

void _trialTests() {
  testWidgets('finished trials: today, yesterday, and one past the follow-up window; a tap opens the member', (tester) async {
    final server = DeskServer()
      ..answersGet(ApiEndpoints.trialsNotConverted, [_trialJson(), _trialJson(name: 'هدى', days: 1), _trialJson(name: 'ليلى', days: 15, closed: true)]);
    await server.open(tester, const NotConvertedTrialsScreen());

    expect(find.textContaining('(اليوم)'), findsOneWidget);
    expect(find.textContaining('(من يوم واحد)'), findsOneWidget);
    expect(find.text('أكثر من 14 يوم'), findsOneWidget);
    await tester.tap(find.text('ليلى'));
    await tester.pumpAndSettle();
    expect(find.text('opened /members/m-2'), findsOneWidget);
  });

  testWidgets('a list that failed to load never reads as "everyone bought a package"', (tester) async {
    await DeskServer().open(tester, const NotConvertedTrialsScreen());

    expect(find.text('تعذر تحميل القائمة'), findsOneWidget);
    expect(find.text('لا أحد في القائمة'), findsNothing);
  });

  test("the owner's totals and each coach's numbers come from the right fields", () {
    final numbers = PtDashboard.fromJson(const {
      'totals': {'activeTrials': 3, 'notConvertedTrials': 2, 'newPaidPackages': 4, 'renewals': 5, 'sessionsLogged': 90},
      'coaches': [
        {'trainerId': 't-1', 'trainerName': 'عمر', 'trialsFinished': 6, 'trialsConverted': 4, 'conversionRate': 66.7, 'newPaidPackages': 4, 'renewals': 1, 'sessionsLogged': 40},
        {'trainerId': 't-2'},
      ],
    });
    final [omar, quiet] = numbers.coaches;

    expect((numbers.activeTrials, numbers.notConverted, numbers.totals.packagesSold), (3, 2, 9));
    expect((omar.trainerName, omar.trialsFinished, omar.trialsConverted, omar.conversionRate), ('عمر', 6, 4, 66.7));
    expect((omar.packagesSold, omar.sessionsLogged), (5, 40));
    expect((quiet.trialsFinished, quiet.trialsConverted, quiet.conversionRate, quiet.packagesSold), (0, 0, 0, 0));
  });
}
