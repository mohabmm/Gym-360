import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/assign_trainer_form.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

/// The staff app is the controller: a member is added together with a required coach
/// and any number of sessions.
/// Logged-in desk user with the given staff role.
class _FakeAuth extends AuthNotifier {
  final String role;
  _FakeAuth(this.role);

  @override
  Future<AuthState> build() async => AuthState(status: AuthStatus.authenticated, staffRole: role);
}

/// The form reads pt.trial_sessions (free-trial switch); these tests run on the PT defaults.
class _PtFlags implements FeatureFlagService {
  final bool trials;
  _PtFlags({this.trials = true});

  @override
  FeatureFlags get current {
    final defaults = FeatureFlags.ptDefaults();
    return FeatureFlags(
      values: {...defaults.values, FeatureFlagKeys.ptTrialSessions: trials},
      preset: defaults.preset,
      origin: defaults.origin,
    );
  }
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => current;
  @override
  Future<FeatureFlags> refresh() async => current;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

void main() {
  const coach = UserModel(id: 'coach-1', email: 'c@gym.eg', firstName: 'Omar', lastName: 'Coach', role: 'trainer', status: 'active');

  group('validateSessionCount', () {
    String? check(String v, {bool trial = false}) => validateSessionCount(v, isTrial: trial, isArabic: false);

    test('accepts any number from 1 to 100', () {
      expect(check('1'), isNull);
      expect(check('7'), isNull);
      expect(check('100'), isNull);
    });

    test('rejects empty, zero and more than 100', () {
      expect(check(''), isNotNull);
      expect(check('0'), isNotNull);
      expect(check('101'), isNotNull);
    });

    test('a free trial allows 1 to 20', () {
      expect(check('1', trial: true), isNull);
      expect(check('20', trial: true), isNull);
      expect(check('0', trial: true), isNotNull);
      expect(check('21', trial: true), isNotNull);
    });
  });

  group('quickAssignPayload', () {
    AssignTrainerDraft draft({String sessions = '7', String price = ''}) => AssignTrainerDraft()
      ..trainerId = coach.id
      ..sessions.text = sessions
      ..price.text = price;

    Map<String, dynamic> body(AssignTrainerDraft d) =>
        quickAssignPayload((gymId: 'g1', memberId: 'm1', assignedBy: 'desk-1'), d);

    test('free sessions send the coach and count with no price or payment', () {
      expect(body(draft()), {
        'gymId': 'g1',
        'trainerId': 'coach-1',
        'memberId': 'm1',
        'sessionCount': 7,
        'assignedBy': 'desk-1',
      });
    });

    test('a priced package also sends the price and payment method', () {
      final paid = body(draft(sessions: '6', price: '1200'));
      expect(paid['totalPrice'], 1200);
      expect(paid['paymentMethod'], 'Cash');
    });
  });

  group('AddMemberScreen', () {
    Future<void> pump(WidgetTester tester, List<UserModel> trainers, {String role = 'owner', bool trials = true}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          trainersProvider.overrideWith((ref) async => trainers),
          authProvider.overrideWith(() => _FakeAuth(role)),
          featureFlagServiceProvider.overrideWithValue(_PtFlags(trials: trials)),
        ],
        child: const MaterialApp(home: AddMemberScreen()),
      ));
      await tester.pumpAndSettle();
    }

    // A walk-in could not be given a free trial: only the "Assign Trainer" dialog offered it.
    testWidgets('pt.trial_sessions on: a new member can start on a free trial (1 to 20 sessions)', (tester) async {
      await pump(tester, const [coach]);

      expect(find.text('Free trial'), findsOneWidget);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '21');
      await tester.tap(find.widgetWithText(AppButton, 'Add Member'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a number from 1 to 20'), findsOneWidget);
      expect(find.byKey(const ValueKey('assign-price')), findsNothing, reason: 'a trial has no price');
    });

    testWidgets('pt.trial_sessions off: no free-trial switch', (tester) async {
      await pump(tester, const [coach], trials: false);

      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('coach and number of sessions are required', (tester) async {
      await pump(tester, const [coach]);

      expect(find.text('Coach and sessions'), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Add Member'));
      await tester.pumpAndSettle();

      expect(find.text('Pick a coach'), findsWidgets);
      expect(find.text('Enter a number from 1 to 100'), findsOneWidget);
    });

    testWidgets('a member cannot be added while the gym has no approved coach', (tester) async {
      await pump(tester, const []);

      expect(find.text(noCoachesText(false)), findsOneWidget);
      final button = tester.widget<AppButton>(find.widgetWithText(AppButton, 'Add Member'));
      expect(button.onPressed, isNull);
    });

    testWidgets('email is required because members sign in with it', (tester) async {
      await pump(tester, const [coach]);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Sara');
      await tester.enterText(fields.at(1), 'Member');
      await tester.enterText(fields.at(2), '01000000123');

      await tester.tap(find.widgetWithText(AppButton, 'Add Member'));
      await tester.pumpAndSettle();

      expect(find.text('Email (used to sign in)'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
    });

    testWidgets('says where the first password shows, and that the member then chooses a new one', (tester) async {
      await pump(tester, const [coach]);

      expect(find.text('Their password for the first sign-in shows after adding them. The app then asks them to choose a new one.'), findsOneWidget);
    });

    testWidgets('with no coach, an owner can add one right from the form', (tester) async {
      await pump(tester, const []);

      expect(find.widgetWithText(OutlinedButton, 'Add coach'), findsOneWidget);
    });

    testWidgets('a receptionist can also add a coach from the form', (tester) async {
      await pump(tester, const [], role: 'receptionist');

      expect(find.text(noCoachesText(false)), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Add coach'), findsOneWidget);
    });

    testWidgets('a role without add-coach permission sees only the message', (tester) async {
      await pump(tester, const [], role: 'unknown');

      expect(find.text(noCoachesText(false)), findsOneWidget);
      expect(find.text('Add coach'), findsNothing);
    });

    testWidgets('with coaches, a manager also gets a New coach shortcut', (tester) async {
      await pump(tester, const [coach], role: 'manager');

      expect(find.widgetWithText(TextButton, 'New coach'), findsOneWidget);
    });
  });
}
