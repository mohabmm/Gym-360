import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_cards.dart';
import 'package:gymapp_trainee/features/home/presentation/screens/home_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../phone/session_fixtures.dart';
import 'languages.dart';
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('home', _homeTests);
  group('the greeting', _greetingTests);
  group('what the gym announced', _announcementTests);
  group('the next booked session', _nextSessionTests);
  group('asking for a package', _packageTests);
  group('the package asked for', _changePackageTests);
  group('asking to renew', _renewedTests);
}

void _betweenPackagesTests() {
  // They were told "once the desk sets your coach…", as if they had just joined.
  memberTest('a member the gym removed is told so, and whom to ask', (tester, app) async {
    final before = member();
    app.server.answers[ApiEndpoints.profile] = {
      ...before,
      'gymMemberships': [
        {...(before['gymMemberships'] as List).first as Map<String, dynamic>, 'isActive': false},
      ],
    };
    app.server.refuse(ApiEndpoints.myPackages, 403, 'NOT_A_MEMBER_OF_GYM');
    app.server.answers[ApiEndpoints.sessions] = <Object>[];
    app.server.refuse(ApiEndpoints.myExerciseProgress, 400, 'GYM_CONTEXT_REQUIRED');
    await app.open(tester);

    expect(find.text('عضويتك في الجيم مش شغالة دلوقتي'), findsOneWidget);
    expect(find.textContaining('كلّم الاستقبال'), findsOneWidget);
    expect(find.textContaining('أول ما الاستقبال يحدد مدربك'), findsNothing);
  });

  // "0 kg lifted" is a lie to someone who trained: the numbers just did not come.
  memberTest('while the kilos lifted are not known, home shows a dash and not a zero', (tester, app) async {
    app.server.refuse(ApiEndpoints.myExerciseProgress, 500);
    await app.open(tester);
    final kilos = find.ancestor(of: find.text('كجم اترفعت'), matching: find.byType(Column)).first;

    expect(find.descendant(of: kilos, matching: find.text('—')), findsOneWidget);
    expect(find.descendant(of: kilos, matching: find.text('0')), findsNothing);
  });
}

void _homeActionTests() {
  memberTest('pulling it down asks for everything on it again', (tester, app) async {
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'remainingSessions': 1},
      ],
    };
    await app.open(tester);
    final shown = [
      ApiEndpoints.myPackages,
      ApiEndpoints.sessions,
      ApiEndpoints.upcomingSessions,
      ApiEndpoints.packageInterestMine,
      ApiEndpoints.myExerciseProgress,
      ApiEndpoints.progressJourney,
      ApiEndpoints.progressDashboard,
      ApiEndpoints.myPlan,
    ];
    final before = {for (final path in shown) path: app.server.reads(path)};

    await tester.fling(find.byType(CustomScrollView), const Offset(0, 2500), 4000);
    await MemberApp.settle(tester);

    expect([for (final path in shown) if (app.server.reads(path) <= before[path]!) path], isEmpty);
  });

  memberTest('the gym\'s logo opens checking in, only where the gym uses it', (tester, app) async {
    final logo = find.bySemanticsLabel('الدخول إلى النادي');
    await app.open(tester);
    await app.tap(tester, logo);
    expect(app.at, AppRoutes.checkin);

    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.restart(tester);

    expect(logo, findsNothing);
  });

  memberTest('a coach nobody wrote on the package is the one the desk assigned', (tester, app) async {
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'trainerName': ' '},
      ],
    };
    await app.open(tester);

    expect(find.descendant(of: find.byKey(const Key('journey_hero')), matching: find.textContaining('Omar')), findsOneWidget);
  });
}

void _homeTests() {
  _betweenPackagesTests();
  _homeActionTests();
}

void _greetingTests() {
  for (final (hour, ar, en) in const [
    (6, 'صباح الخير', 'Good morning'),
    (11, 'صباح الخير', 'Good morning'),
    (12, 'مساء الخير', 'Good afternoon'),
    (16, 'مساء الخير', 'Good afternoon'),
    (17, 'مساء الخير', 'Good evening'),
  ]) {
    test('at $hour the member is greeted with "$ar" / "$en"', () {
      final now = DateTime(2026, 12, 20, hour);
      expect((homeGreeting(now, isArabic: true), homeGreeting(now, isArabic: false)), (ar, en));
    });
  }
}

void _announcementTests() {
  Map<String, dynamic> announcement(int i, {String? titleAr}) =>
      {'id': 'a$i', 'gymId': 'gym-1', 'title': 'News $i', 'content': 'Text $i', 'titleAr': titleAr, 'category': 'General', 'status': 'Published'};
  final path = ApiEndpoints.gymAnnouncements(const GymId('gym-1'));

  memberTest('the latest three are on home, in Arabic where the gym wrote it, and lead to the rest', (tester, app) async {
    app.server.answers[path] = {
      'items': [announcement(1, titleAr: 'خبر 1'), announcement(2), announcement(3), announcement(4)],
    };
    await app.open(tester);

    expect([for (final text in ['خبر 1', 'News 1', 'News 2', 'News 3', 'News 4']) find.text(text).evaluate().length], [1, 0, 1, 1, 0]);
    await app.tap(tester, find.text('News 2'));
    expect(app.at, AppRoutes.announcements);
  });

  memberTest('nothing announced leaves no empty box', (tester, app) async {
    app.server.answers[path] = {'items': <dynamic>[]};
    await app.open(tester);

    expect(find.text('إعلانات الجيم'), findsNothing);
  });
}

void _nextSessionTests() {
  Map<String, dynamic> booked(String id, int day, {String coach = 'trainer-1'}) =>
      {...sessionJson(bookedSession(id, DateTime.now().add(Duration(days: day)))), 'trainerId': coach};

  for (final (coach, says) in const [('trainer-1', 'مع Omar'), ('trainer-9', 'مع المدرب')]) {
    memberTest('is the first one, "$says" when it is with $coach, and opens the sessions', (tester, app) async {
      app.server.answers[ApiEndpoints.upcomingSessions] = [booked('n1', 2, coach: coach), booked('n2', 9)];
      await app.open(tester);

      await app.tap(tester, find.text(says));

      expect(app.at, AppRoutes.schedule);
    });
  }
}

const _sent = Key('interest_request_sent');

Map<String, dynamic> _running(int left) => {
      'items': [
        {...runningPackageJson(), 'remainingSessions': left},
        ...finishedPackagesJson(),
      ],
    };
Map<String, dynamic> _pending(String? package, {int? sessions}) =>
    {'pending': true, 'createdAt': '2026-12-20T10:00:00Z', 'requestedPackageName': package, 'requestedSessions': sessions};

void _packageTests() {
  memberTest('with 2 left the member picks one, the desk gets it, and every renew button says it was sent', (tester, app) async {
    app.server.answers[ApiEndpoints.myPackages] = _running(2);
    await app.open(tester);

    await app.tap(tester, find.byType(InterestButton).first);
    await app.tap(tester, find.byKey(const Key('interest_package_t20')));
    app.server.answers[ApiEndpoints.packageInterestMine] = _pending('20 Sessions');
    await app.tap(tester, find.byKey(const Key('interest_send_package')));

    expect(app.server.sent('POST', ApiEndpoints.packageInterest), [
      {'sourcePackageId': 'pkg-1', 'templateId': 't20'},
    ]);
    expect(find.text('تم! سيتواصل معك الاستقبال قريبًا'), findsOneWidget);
    for (final path in [AppRoutes.home, AppRoutes.membership]) {
      await app.go(tester, path);
      expect(find.byKey(_sent), findsWidgets, reason: path);
      expect(find.descendant(of: find.byType(InterestButton), matching: find.byType(FilledButton)), findsNothing, reason: path);
    }
  });

  memberTestInBothLanguages('that did not go says so, and the button is still there', given: (app) {
    app.server.answers[ApiEndpoints.myPackages] = _running(1);
    app.server.answers[ApiEndpoints.packageTemplates] = <dynamic>[];
    app.server.refuse(ApiEndpoints.packageInterest, 500);
  }, (tester, app, isArabic) async {
    await app.tap(tester, find.byType(InterestButton).first);

    expect(find.text(isArabic ? 'تعذّر الإرسال، حاول مرة أخرى' : 'Could not send, please try again'), findsOneWidget);
    expect(find.byKey(_sent), findsNothing);
    expectOneLanguage(tester, app);
  });
}

void _changePackageTests() {
  for (final (what, mine) in [
    ('by its name', _pending('20 Sessions', sessions: 10)),
    ('by its size when the gym renamed it', _pending('العرض القديم', sessions: 20)),
  ]) {
    memberTest('the one asked for is found $what, and can be changed', (tester, app) async {
      app.server.answers
        ..[ApiEndpoints.myPackages] = _running(1)
        ..[ApiEndpoints.packageInterestMine] = mine;
      await app.open(tester);

      await app.tap(tester, find.byKey(const Key('interest_change_package')).first);
      expect(find.descendant(of: find.byKey(const Key('interest_package_t20')), matching: find.byIcon(Icons.radio_button_checked)),
          findsOneWidget);
      await app.tap(tester, find.byKey(const Key('interest_package_t10')));
      await app.tap(tester, find.byKey(const Key('interest_send_package')));

      expect((app.server.sent('POST', ApiEndpoints.packageInterest).single as Map)['templateId'], 't10');
      expect(find.text('تم تغيير الباقة'), findsOneWidget);
    });
  }

  memberTestInBothLanguages('the list and the request are in the member\'s language', given: (app) {
    app.server.answers
      ..[ApiEndpoints.myPackages] = _running(1)
      ..[ApiEndpoints.packageInterestMine] = _pending(null, sessions: 12);
  }, (tester, app, isArabic) async {
    expectOneLanguage(tester, app);
    await app.tap(tester, find.byKey(const Key('interest_change_package')).first);
    expectOneLanguage(tester, app);
  });
}

void _renewedTests() {
  // The old package's last session went on asking for a renewal the member had already paid for.
  memberTest('is not offered to a member who already renewed', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        {...runningPackageJson(), 'remainingSessions': 1},
        {...runningPackageJson(), 'id': 'pkg-2', 'remainingSessions': 10, 'assignedAt': '2026-12-20T10:00:00Z'},
      ],
    };
    await app.open(tester);

    for (final path in [AppRoutes.home, AppRoutes.membership, AppRoutes.schedule, '/more/exercise-progress/session/s3']) {
      await app.go(tester, path);
      expect(find.byType(InterestButton), findsNothing, reason: path);
    }
  });

  // It came eighth, under the plan, the challenge and the diet: at the one moment that matters
  // the screen said «كمّل» with nothing to press.
  memberTest('after the free trial, the offer to go on comes right under the first card', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [trialPackageJson()],
    };
    await app.open(tester);
    await app.go(tester, AppRoutes.home);

    final offer = tester.getTopLeft(find.byType(InterestButton).first).dy;
    expect(offer, greaterThan(tester.getTopLeft(find.byKey(const Key('journey_hero'))).dy));
    expect(offer, lessThan(tester.getTopLeft(find.byType(LatestSessionCard, skipOffstage: false).first).dy));
  });

  memberTest('a new trial beside a running package is not called a free trial', (tester, app) async {
    app.server.answers[ApiEndpoints.myPackages] = {
      'items': [
        runningPackageJson(),
        {...trialPackageJson(), 'status': 'Active', 'remainingSessions': 3},
      ],
    };
    await app.open(tester);

    expect(find.descendant(of: find.byKey(const Key('journey_hero')), matching: find.text('تجربة مجانية')), findsNothing);

    expect(find.byKey(const Key('journey_sessions_left')), findsOneWidget);
  });
}
