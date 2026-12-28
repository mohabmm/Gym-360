import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/billing/data/package_sale_guard.dart';
import 'package:gymapp_gym/features/billing/presentation/providers/billing_provider.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/assign_package_screen.dart';
import 'package:gymapp_gym/features/billing/presentation/widgets/assign_package_sections.dart';
import 'package:gymapp_gym/features/members/presentation/providers/members_provider.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/current_coach.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/held_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _mona = UserModel(
  id: 'member-1',
  email: 'mona@gym.eg',
  firstName: 'Mona',
  lastName: 'Ali',
  phone: '01001234567',
  memberNumber: '0012',
  role: 'trainee',
);
const _omar = UserModel(id: 'coach-1', email: 'o@gym.eg', firstName: 'Omar', lastName: 'Coach', role: 'trainer');
const _sara = UserModel(id: 'coach-2', email: 's@gym.eg', firstName: 'Sara', lastName: 'Coach', role: 'trainer');
const _template = SessionPackageTemplateModel(
  id: 'tpl-12',
  gymId: 'gym-1',
  name: '12 sessions',
  sessionCount: 12,
  totalPrice: 1800,
  currency: 'EGP',
);
const _smaller = SessionPackageTemplateModel(id: 'tpl-8', gymId: 'gym-1', name: '8 sessions', sessionCount: 8, totalPrice: 1300, currency: 'EGP');

/// What the desk sees for one test: current coach (if any), and where the screen was opened from.
class _Desk {
  final SessionPackageModel? currentCoach;
  final String? fromMemberProfile;
  final List<SessionPackageTemplateModel> templates;
  final String role;

  /// The server saves the sale but its answer never reaches the desk (a gateway timeout).
  final bool answerLost;

  /// The lost sale reaches the member's packages only after the desk was told it failed.
  final bool savedLate;

  /// The gym has no coach yet.
  final bool noCoaches;

  const _Desk({
    this.currentCoach,
    this.fromMemberProfile,
    this.templates = const [_template],
    this.role = AppConstants.roleManager,
    this.answerLost = false,
    this.savedLate = false,
    this.noCoaches = false,
  });
}

/// How many times the page under the screen read the gym's running packages.
int _homeReads = 0;

/// The gym's coaches as the server lists them now; a coach added at the desk joins the list.
final _coachesOnServer = <UserModel>[];

/// A fake server that accepts a package sale, and a tall screen so nothing needs scrolling.
TestApiClient _serverAndScreen(WidgetTester tester, _Desk desk) {
  final t = buildTestApiClient();
  t.adapter.onPost(
    ApiEndpoints.assignPackage,
    respond: (_) => desk.answerLost ? t.adapter.error(504, message: 'Gateway timeout') : t.adapter.created('pkg-1'),
  );
  // The member's packages, read around every sale: the new one is there once the sale was sent.
  t.adapter.onGet(
    ApiEndpoints.sessionPackages,
    respond: (_) => t.adapter.ok([
      if (_saleListed(t, desk)) {'id': 'pkg-1'},
    ]),
  );
  tester.view.physicalSize = const Size(1200, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return t;
}

int _salesSent(TestApiClient t) => t.adapter.recorded.where((r) => r.method == 'POST').length;

/// Whether the member's packages already show the sale. A sale saved late is missing from
/// the two reads around the first try, and there from the third (before the second try).
bool _saleListed(TestApiClient t, _Desk desk) {
  // The sale's own reads: the page also reads every package, for what is still owed.
  final reads = t.adapter.recorded.where((r) => r.method == 'GET' && r.q('status') == 'Active').length;
  return _salesSent(t) > 0 && (!desk.savedLate || reads > 2);
}

List<Override> _overrides(TestApiClient t, _Desk desk) => [
      apiClientProvider.overrideWithValue(t.apiClient),
      currentGymIdProvider.overrideWithValue('gym-1'),
      isFeatureEnabledProvider.overrideWith((ref, key) => key == FeatureFlagKeys.ptPackageScan),
      memberSearchProvider.overrideWith((ref, q) async => q.contains('mon') || q.contains('12') ? [_mona] : []),
      memberDetailProvider.overrideWith((ref, id) async => _mona),
      memberCurrentCoachProvider.overrideWith((ref, id) async => desk.currentCoach),
      trainersProvider.overrideWith((ref) async => desk.noCoaches ? [..._coachesOnServer] : [_omar]),
      packageTemplatesProvider.overrideWith((ref) async => desk.templates),
      staffRoleProvider.overrideWithValue(desk.role),
      activePackagesProvider.overrideWith((ref) async {
        _homeReads++;
        return const [];
      }),
    ];

/// The screen opened by its own address, with nothing underneath (a web reload or a link).
Future<void> _pumpByAddress(WidgetTester tester, _Desk desk) async {
  final t = _serverAndScreen(tester, desk);
  final router = GoRouter(
    initialLocation: RoutePaths.assignPackage,
    routes: [
      GoRoute(path: RoutePaths.dashboard, builder: (_, __) => const Scaffold(body: Text('desk home'))),
      GoRoute(
        path: RoutePaths.assignPackage,
        builder: (_, __) => AssignPackageScreen(initialMemberId: desk.fromMemberProfile),
      ),
      // Stands in for the Add Trainer form: saving there creates the coach and returns his id.
      GoRoute(
        path: RoutePaths.addTrainer,
        builder: (context, __) => Scaffold(
          body: TextButton(
            onPressed: () {
              _coachesOnServer.add(_omar);
              context.pop(_omar.id);
            },
            child: const Text('save the new coach'),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: _overrides(t, desk),
    child: MaterialApp.router(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
}

Future<TestApiClient> _pump(WidgetTester tester, [_Desk desk = const _Desk()]) async {
  final t = _serverAndScreen(tester, desk);
  await tester.pumpWidget(ProviderScope(
    overrides: _overrides(t, desk),
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // The page underneath shows a desk number, as the real home does.
      home: Consumer(
        builder: (context, ref, _) {
          ref.watch(activePackagesProvider);
          return Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AssignPackageScreen(initialMemberId: desk.fromMemberProfile),
              )),
              child: const Text('open'),
            ),
          );
        },
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return t;
}

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('member-search')), text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

bool _canAssign(WidgetTester tester) {
  final button = find.descendant(
    of: find.byKey(const ValueKey('assign-package')),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );
  return tester.widget<ButtonStyleButton>(button).onPressed != null;
}

void main() {
  setUp(() {
    _coachesOnServer.clear();
    _homeReads = 0;
  });
  _findingTheMember();
  _coachAndPackage();
  _confirmedSale();
  _renewalWithTheSameCoach();
  _gymWithNoCoaches();
  _secondTryAfterALostAnswer();
  _leavingDuringASale();
}

/// The first try (12 sessions) gets no answer and is saved late; the desk picks 8 sessions
/// and tries again. Nothing is sent twice, but "Package sold" then named the wrong package.
void _secondTryAfterALostAnswer() {
  testWidgets('a second try with another package says the first try was saved, not "Package sold"', (tester) async {
    const lostThenSaved = _Desk(
      fromMemberProfile: 'member-1',
      currentCoach: SessionPackageModel(id: 'p0', trainerId: 'coach-1', remainingSessions: 1),
      templates: [_template, _smaller],
      answerLost: true,
      savedLate: true,
    );
    final t = await _pump(tester, lostThenSaved);
    await _pickPackageAndAssign(tester);
    await _confirm(tester);
    expect(find.byType(AssignPackageScreen), findsOneWidget, reason: 'the first try failed: the screen stays');
    expect(_homeReads, 2, reason: 'a sale that seems to have failed may be saved: the numbers are read again');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await _pickPackageAndAssign(tester, template: 'tpl-8');
    await _confirm(tester);

    expect(_salesSent(t), 1, reason: 'the second try sends nothing');
    expect(find.text("The first try was already saved. Check the member's package before selling again."), findsOneWidget);
    expect(find.text('Package sold'), findsNothing);
  });

  test('the two lines the desk can read once a sale counts as done', () {
    expect(saleDoneText(SaleOutcome.saved, isArabic: true), 'اتباعت الباقة');
    expect(
      saleDoneText(SaleOutcome.savedByEarlierTry, isArabic: true),
      'المحاولة الأولى اتسجلت بالفعل. راجع باقة العضو قبل ما تبيع تاني.',
    );
  });
}

/// A renewal whose sale was confirmed, with the server's answer still on its way.
Future<(TestApiClient, HeldAnswers)> _sellWithTheAnswerHeld(WidgetTester tester) async {
  final t = await _pump(tester, _renewal);
  final held = holdAnswers(t);
  await _pickPackageAndAssign(tester);
  await tester.tap(find.text('Confirm'));
  await _pumpAWhile(tester);
  return (t, held);
}

/// The button shows a spinner while the sale is on its way, so the screen never settles:
/// one frame to start what was asked for, then long enough for a page to slide away.
Future<void> _pumpAWhile(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void _leavingDuringASale() {
  testWidgets('Assign is off while a sale is on its way: tapping it again sends nothing', (tester) async {
    final (t, held) = await _sellWithTheAnswerHeld(tester);

    expect(_canAssign(tester), isFalse);
    await tester.tap(find.byKey(const ValueKey('assign-package')), warnIfMissed: false);
    await _pumpAWhile(tester);
    expect(find.text('Confirm'), findsNothing);

    held.release();
    await tester.pumpAndSettle();
    expect(_salesSent(t), 1);
  });

  testWidgets('Back does nothing while a sale is on its way', (tester) async {
    final (_, held) = await _sellWithTheAnswerHeld(tester);

    await tester.binding.handlePopRoute();
    await _pumpAWhile(tester);
    expect(find.byType(AssignPackageScreen), findsOneWidget);

    held.release();
    await tester.pumpAndSettle();
    expect(find.text('Package sold'), findsOneWidget);
  });

  // The reload went through the screen's own ref, which throws once the screen is gone:
  // the sale was saved, but the home screen kept the old numbers.
  testWidgets('the screen is gone before the answer: the sale is still reported and the numbers reload', (tester) async {
    final (_, held) = await _sellWithTheAnswerHeld(tester);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await _pumpAWhile(tester);
    expect(find.byType(AssignPackageScreen), findsNothing);
    final readsBefore = _homeReads;

    held.release();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Package sold'), findsOneWidget);
    expect(_homeReads, readsBefore + 1, reason: 'the page underneath reads its numbers again');
  });
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.text('Confirm'));
  await tester.pumpAndSettle();
}

/// The coach step was an empty list of choices with no word of why: a dead end at the desk.
void _gymWithNoCoaches() {
  const noCoaches = _Desk(fromMemberProfile: 'member-1', noCoaches: true, role: AppConstants.roleReceptionist);

  testWidgets('no coaches: the desk is told why, adds a coach from here and he is picked for the sale', (tester) async {
    await _pumpByAddress(tester, noCoaches);

    expect(find.text('No approved coaches yet. Add a coach first.'), findsOneWidget);
    expect(find.byKey(const ValueKey('trainer-dropdown')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('add-coach')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('save the new coach'));
    await tester.pumpAndSettle();

    expect(find.text('Omar Coach'), findsOneWidget, reason: 'the new coach is already picked');
    await tester.tap(find.byKey(const ValueKey('template-tpl-12')));
    await tester.pumpAndSettle();
    expect(_canAssign(tester), isTrue);
  });

  // The dropdown crashes when it is handed a coach missing from its list.
  testWidgets('the picked coach is no longer in the coach list: nobody is picked, and no crash', (tester) async {
    _coachesOnServer.add(_omar);
    await _pump(tester, noCoaches);
    await tester.tap(find.byKey(const ValueKey('trainer-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Omar Coach').last);
    await tester.pumpAndSettle();

    _coachesOnServer
      ..clear()
      ..add(_sara);
    ProviderScope.containerOf(tester.element(find.byType(AssignPackageScreen))).invalidate(trainersProvider);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Omar Coach'), findsNothing);
    expect(find.text('Choose coach'), findsOneWidget);
  });

  testWidgets('no coaches, and a role that may not add one: told who can, with no button', (tester) async {
    await _pumpByAddress(tester, const _Desk(fromMemberProfile: 'member-1', noCoaches: true, role: ''));

    expect(find.text('No coaches yet. Ask a manager or the owner to add one.'), findsOneWidget);
    expect(find.byKey(const ValueKey('add-coach')), findsNothing);
  });
}

/// A member who still has sessions keeps his coach; the server's "current package" often
/// comes without the coach's name.
const _renewal = _Desk(
  fromMemberProfile: 'member-1',
  currentCoach: SessionPackageModel(id: 'p0', trainerId: 'coach-1', remainingSessions: 1),
);

Future<void> _pickPackageAndAssign(WidgetTester tester, {String template = 'tpl-12'}) async {
  await tester.tap(find.byKey(ValueKey('template-$template')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('assign-package')));
  await tester.pumpAndSettle();
}

void _renewalWithTheSameCoach() {
  testWidgets('the locked coach and the confirm sentence name the coach from the coach list', (tester) async {
    await _pump(tester, _renewal);

    expect(find.text('Coach Omar Coach'), findsOneWidget);
    await _pickPackageAndAssign(tester);
    expect(find.textContaining('12 sessions with Coach Omar Coach for Mona Ali'), findsOneWidget);
  });

  testWidgets('opened by its own address: after the sale the desk lands on home, not a blank page', (tester) async {
    await _pumpByAddress(tester, _renewal);

    await _pickPackageAndAssign(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('desk home'), findsOneWidget);
  });

  testWidgets('a sale the server saved without answering counts as done and is not offered again', (tester) async {
    final t = await _pump(
      tester,
      const _Desk(fromMemberProfile: 'member-1', currentCoach: SessionPackageModel(id: 'p0', trainerId: 'coach-1', remainingSessions: 1), answerLost: true),
    );

    await _pickPackageAndAssign(tester);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(_salesSent(t), 1);
    expect(find.text('Package sold'), findsOneWidget);
    expect(find.text('open'), findsOneWidget, reason: 'the screen closed: there is no button left to sell it again');
  });

  test('the confirm sentence leaves no gap when the coach is not known', () {
    const parties = (coach: null, member: 'Mona Ali', price: '1,800 EGP');

    expect(assignSummary(parties, sessions: 12, isArabic: false), '12 sessions for Mona Ali — 1,800 EGP.');
    final arabic = assignSummary(parties, sessions: 12, isArabic: true);
    expect(arabic, isNot(contains('الكابتن')));
    expect(arabic, isNot(contains('  ')));
  });
}

void _findingTheMember() {
  testWidgets('staff search by name instead of typing a member id', (tester) async {
    await _pump(tester);

    expect(find.text('Search by name, phone or member number'), findsOneWidget);
    expect(find.text('Pick the member first'), findsOneWidget);
    await _search(tester, 'mon');

    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text('#0012'), findsOneWidget);
    expect(find.text('01001234567'), findsOneWidget);
    await tester.tap(find.text('Mona Ali'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selected-member')), findsOneWidget);
    expect(find.byKey(const ValueKey('trainer-dropdown')), findsOneWidget);
  });

  testWidgets('no match says so', (tester) async {
    await _pump(tester);
    await _search(tester, 'zz');
    expect(find.text('No member matches this search'), findsOneWidget);
  });

  testWidgets('opened from a member profile: the member is already chosen and can be changed', (tester) async {
    await _pump(tester, const _Desk(fromMemberProfile: 'member-1'));

    expect(find.byKey(const ValueKey('selected-member')), findsOneWidget);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('member-search')), findsOneWidget);
  });
}

void _coachAndPackage() {
  testWidgets('member with a coach: renewal is locked to that coach', (tester) async {
    await _pump(
      tester,
      const _Desk(
        fromMemberProfile: 'member-1',
        currentCoach: SessionPackageModel(id: 'p0', trainerId: 'coach-1', trainerName: 'Omar', remainingSessions: 3),
      ),
    );

    expect(find.byKey(const ValueKey('locked-coach')), findsOneWidget);
    expect(find.text('Coach Omar'), findsOneWidget);
    expect(find.byKey(const ValueKey('trainer-dropdown')), findsNothing);
  });

  // "13 sessions left" alone read as one package that nobody sold.
  testWidgets('member who renewed early: the locked coach says the sessions left come from two packages', (tester) async {
    const running = SessionPackageModel(id: 'p0', trainerId: 'coach-1', totalSessions: 12, remainingSessions: 1);
    final twoRunning = currentCoachPackage([running, running.copyWith(id: 'p1', remainingSessions: 12)]);
    await _pump(tester, _Desk(fromMemberProfile: 'member-1', currentCoach: twoRunning));

    expect(find.textContaining('13 sessions left (2 packages) with this coach'), findsOneWidget);
  });

  testWidgets('no packages yet: a manager can create one from here', (tester) async {
    await _pump(tester, const _Desk(templates: []));

    await tester.tap(find.byKey(const ValueKey('create-package-template')));
    await tester.pumpAndSettle();

    expect(find.text('Session Packages'), findsOneWidget, reason: 'Package Templates opens on top');
  });

  testWidgets('no packages yet: the front desk can create one from here too', (tester) async {
    await _pump(tester, const _Desk(templates: [], role: AppConstants.roleReceptionist));

    expect(find.textContaining('Ask a manager or the owner'), findsNothing);
    expect(find.byKey(const ValueKey('scan-package-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('create-package-template')));
    await tester.pumpAndSettle();

    expect(find.text('Session Packages'), findsOneWidget);
  });
}

void _confirmedSale() {
  // The package was sold and its 1,800 never reached the owner's income: nobody was asked.
  testWidgets('the sale says how the member paid, and "not paid yet" records no money', (tester) async {
    for (final (choice, confirm, sent) in [('Card', 'Paid: Card', 'Card'), ('Not paid yet', 'Paid: not yet', null)]) {
      final t = await _pump(tester, _renewal);
      await tester.tap(find.byKey(const ValueKey('template-tpl-12')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('paid-by')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('assign-package')));
      await tester.pumpAndSettle();
      expect(find.textContaining(confirm), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();

      expect(t.adapter.recorded.firstWhere((r) => r.method == 'POST').bodyAsMap!['paymentMethod'], sent);
      expect(t.adapter.recorded.firstWhere((r) => r.method == 'POST').bodyAsMap!['notPaidYet'], sent == null ? true : null);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('member, coach and package → confirm → POST without assignedBy', (tester) async {
    final t = await _pump(tester, const _Desk(fromMemberProfile: 'member-1'));

    expect(_canAssign(tester), isFalse);
    await tester.tap(find.byKey(const ValueKey('trainer-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Omar Coach').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('template-tpl-12')));
    await tester.pumpAndSettle();
    expect(find.textContaining('150'), findsWidgets, reason: 'per-session price is shown');
    expect(_canAssign(tester), isTrue);

    await tester.tap(find.byKey(const ValueKey('assign-package')));
    await tester.pumpAndSettle();
    expect(find.textContaining('12 sessions with Coach Omar Coach for Mona Ali'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    final body = t.adapter.recorded.firstWhere((r) => r.method == 'POST').bodyAsMap!;
    expect(body, {'gymId': 'gym-1', 'memberId': 'member-1', 'trainerId': 'coach-1', 'templateId': 'tpl-12', 'paymentMethod': 'Cash'});
    expect(find.text('Package sold'), findsOneWidget);
    expect(find.text('open'), findsOneWidget);
  });
}
