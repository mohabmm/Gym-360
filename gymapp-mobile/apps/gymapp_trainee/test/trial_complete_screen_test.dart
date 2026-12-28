import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/features/communication/presentation/providers/communication_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/trial_complete_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import 'exercise_progress_fixtures.dart';
import 'features/home/journey_fixtures.dart';
import 'phone/phone_harness.dart';

/// Records the "I'm interested" POST, and the conversation the member opens.
class _Api implements ApiClient {
  Map<String, dynamic>? posted;
  Map<String, dynamic>? conversation;

  /// The server does not open conversations: no signal, or chat is down.
  bool chatIsDown = false;

  @override
  Future<T> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters, required T Function(dynamic data) parser, dynamic cancelToken}) async {
    if (path == ApiEndpoints.conversations) {
      if (chatIsDown) throw const ApiException(message: 'Bad gateway', statusCode: 502);
      conversation = Map<String, dynamic>.from(data as Map);
      return parser('conv-1');
    }
    expect(path, ApiEndpoints.packageInterest);
    posted = Map<String, dynamic>.from(data as Map);
    return parser({'interestId': 'i1', 'alreadyPending': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The PT preset with chat switched on for the gym.
final _withChat = FeatureFlags(
  values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: true, FeatureFlagKeys.communicationChat: true},
  preset: 'pt_module',
  origin: FeatureFlagsOrigin.server,
);

SessionPackageTemplateModel _t(String id, int sessions, double total, {bool active = true}) => SessionPackageTemplateModel(
    id: id, gymId: 'g1', name: '$sessions sessions', sessionCount: sessions, totalPrice: total, currency: 'EGP', isActive: active);

final _recap = TrialRecapModel(
  packageId: 'trial-1',
  trainerId: 'c1',
  trainerName: 'Ahmed',
  note: 'Great start, 3x a week.',
  recommendedSessions: 12,
  sentAt: DateTime(2026, 11, 20),
  trialFinished: true,
);

/// [packages] is the member's real package history; without it the member has just finished a trial.
Future<_Api> _pump(
  WidgetTester tester, {
  TrialRecapModel? recap,
  List<SessionPackageTemplateModel>? templates,
  List<SessionPackageModel>? packages,
  FeatureFlags? flags,
  String locale = 'en',
}) async {
  final api = _Api();
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(FakeFlags(flags)),
      authProvider.overrideWith(SignedInMember.new),
      apiClientProvider.overrideWithValue(api),
      myTrialRecapProvider.overrideWith((ref) async => recap),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
      myExerciseProgressProvider.overrideWith((ref) async => trialBoard()),
      gymPackageTemplatesProvider.overrideWith((ref) async =>
          templates ?? [_t('t8', 8, 1600), _t('t12', 12, 2160), _t('t4', 4, 1000, active: false), _t('t20', 20, 3200)]),
      if (packages == null)
        finishedTrialProvider.overrideWithValue(const SessionPackageModel(id: 'trial-1', isTrial: true, status: 'Exhausted')),
      activePackagesProvider.overrideWith((ref) async => const <SessionPackageModel>[]),
      allPackagesProvider.overrideWith((ref) async => packages ?? const <SessionPackageModel>[]),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const TrialCompleteScreen()),
        GoRoute(path: AppRoutes.chat, builder: (_, __) => const Scaffold(body: Text('chat page'))),
      ]),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
  return api;
}

void _pickingAPackageTests() {
  testWidgets('trial numbers, coach plan, active packages with the coach pick preselected', (tester) async {
    await _pump(tester, recap: _recap);

    expect(find.byKey(const Key('trial_summary')), findsOneWidget);
    expect(find.byKey(const Key('trial_coach_plan')), findsOneWidget);
    expect(find.byKey(const Key('trial_package_t8')), findsOneWidget);
    expect(find.byKey(const Key('trial_package_t4')), findsNothing); // hidden by the owner
    expect(find.descendant(of: find.byKey(const Key('trial_package_t12')), matching: find.byKey(const Key('trial_coach_pick'))),
        findsOneWidget);
    // The button names the picked package, as in the design.
    expect(find.text('Continue with Coach Ahmed · 12 sessions'), findsOneWidget);
    expect(find.byKey(const Key('trial_locked_forecast')), findsOneWidget);
    expect(find.text("Keep everything you've built"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // The trial had one personal best: it read «1 أرقام قياسية» / "1 records".
  for (final (locale, label) in const [('ar', 'رقم قياسي'), ('en', 'record')]) {
    testWidgets('one record in the trial summary is counted in the singular ($locale)', (tester) async {
      await _pump(tester, recap: _recap, locale: locale);

      final summary = find.byKey(const Key('trial_summary'));
      expect(find.descendant(of: summary, matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: summary, matching: find.text(label)), findsOneWidget);
    });
  }

  testWidgets('continue sends the trial package and the picked template', (tester) async {
    final api = await _pump(tester, recap: _recap);

    await tester.tap(find.text('Continue with Coach Ahmed · 12 sessions'));
    await tester.pumpAndSettle();
    expect(api.posted, {'sourcePackageId': 'trial-1', 'templateId': 't12'});
  });

  testWidgets('another package can be picked before continuing', (tester) async {
    final api = await _pump(tester, recap: _recap);

    await tester.tap(find.byKey(const Key('trial_package_t20')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Coach Ahmed · 20 sessions'));
    await tester.pumpAndSettle();
    expect(api.posted?['templateId'], 't20');
  });
}

void _afterTheTrialTests() {
  testWidgets('a member who already bought a package renews here: no trial wording, and the request is on that package',
      (tester) async {
    final api = await _pump(tester, recap: _recap, packages: [
      boughtPackage('paid', at: DateTime(2026, 9, 1)),
      const SessionPackageModel(id: 'trial-1', isTrial: true, status: 'Exhausted'),
    ]);

    expect(find.text('Renew your package'), findsOneWidget);
    expect(find.textContaining('Trial complete'), findsNothing);
    expect(find.byKey(const Key('trial_summary')), findsNothing);
    // The trial was with Coach Ahmed; the package they bought, and renew, is with Bassem.
    expect(find.byKey(const Key('trial_coach_plan')), findsNothing);
    expect(find.textContaining('Ahmed'), findsNothing);
    expect(find.text('Continue with Coach Bassem · 12 sessions'), findsOneWidget);
    await tester.tap(find.byKey(const Key('trial_continue')));
    await tester.pumpAndSettle();
    expect(api.posted?['sourcePackageId'], 'paid');
  });

  // After the trial that is the coach who sent the trial plan (c1). A renewing member used to be
  // sent to that old trial coach too, instead of the coach of the package they bought (t1).
  for (final (who, packages, coachId) in [
    ('a member who just finished the trial', null, 'c1'),
    ('a renewing member', [boughtPackage('paid', at: DateTime(2026, 9, 1))], 't1'),
  ]) {
    testWidgets('"Message coach first" opens $who\'s conversation with their coach, started from the member side',
        (tester) async {
      final api = await _pump(tester, recap: _recap, flags: _withChat, packages: packages);

      await tester.tap(find.byKey(const Key('trial_message_coach')));
      await tester.pumpAndSettle();

      expect(api.conversation, {'gymId': 'g1', 'participant2': coachId});
      expect(find.text('chat page'), findsOneWidget);
    });
  }

  testWidgets('where the gym has no chat there is no button to a dead screen: a line says who to ask', (tester) async {
    await _pump(tester, recap: _recap);

    expect(find.byKey(const Key('trial_message_coach')), findsNothing);
    final line = tester.widget<Text>(find.byKey(const Key('trial_ask_at_gym'))).data!;
    expect(line, contains('Ask Coach Ahmed or the desk at the gym'));
    expect(line, contains('the desk will contact you'));
  });

  // "Pick your package" over nothing to pick: the member who wants to go on had no way to say so.
  testWidgets('no packages set up: the desk will explain, and the member can still say they want to go on', (tester) async {
    await _pump(tester, templates: const []);
    expect(find.byKey(const Key('trial_no_packages')), findsOneWidget);
    expect(find.byKey(const Key('trial_continue')), findsOneWidget);
  });
}

void main() {
  group('asking the coach first', _askCoachTests);

  _pickingAPackageTests();
  _afterTheTrialTests();
}

void _askCoachTests() {
  // The chat list alone cannot start a conversation: a member never written to saw it empty.
  testWidgets('the chat page opens on that conversation, not on the list', (tester) async {
    await _pump(tester, recap: _recap, flags: _withChat);
    final container = ProviderScope.containerOf(tester.element(find.byType(TrialCompleteScreen)));

    await tester.tap(find.byKey(const Key('trial_message_coach')));
    await tester.pumpAndSettle();

    expect(container.read(activeConversationIdProvider), 'conv-1');
  });

  testWidgets('a conversation that does not open says so and stays here, never an empty chat page', (tester) async {
    final api = await _pump(tester, recap: _recap, flags: _withChat);
    api.chatIsDown = true;

    await tester.tap(find.byKey(const Key('trial_message_coach')));
    await tester.pumpAndSettle();

    expect(find.text("The chat didn't open. Try again, or ask the desk at the gym."), findsOneWidget);
    expect(find.text('chat page'), findsNothing);
  });

  testWidgets('with chat on but no coach known yet, a line says who to ask instead of a dead button', (tester) async {
    await _pump(tester, flags: _withChat);

    expect(find.byKey(const Key('trial_message_coach')), findsNothing);
    expect(find.textContaining('Ask your coach or the desk at the gym'), findsOneWidget);
  });
}
