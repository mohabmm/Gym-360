import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/trial_complete_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import 'exercise_progress_fixtures.dart';
import 'features/home/journey_fixtures.dart';

class _Flags implements FeatureFlagService {
  @override
  FeatureFlags get current => FeatureFlags.ptDefaults();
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

/// Records the "I'm interested" POST.
class _Api implements ApiClient {
  Map<String, dynamic>? posted;

  @override
  Future<T> post<T>(String path,
      {dynamic data, Map<String, dynamic>? queryParameters, required T Function(dynamic data) parser, dynamic cancelToken}) async {
    expect(path, ApiEndpoints.packageInterest);
    posted = Map<String, dynamic>.from(data as Map);
    return parser({'interestId': 'i1', 'alreadyPending': false});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
}) async {
  final api = _Api();
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_Flags()),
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
    child: const MaterialApp(
      locale: Locale('en'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: TrialCompleteScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return api;
}

void main() {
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

  testWidgets('a member who already bought a package renews here: no trial wording, and the request is on that package',
      (tester) async {
    final api = await _pump(tester, recap: _recap, packages: [
      boughtPackage('paid', at: DateTime(2026, 9, 1)),
      const SessionPackageModel(id: 'trial-1', isTrial: true, status: 'Exhausted'),
    ]);

    expect(find.text('Renew your package'), findsOneWidget);
    expect(find.textContaining('Trial complete'), findsNothing);
    expect(find.byKey(const Key('trial_summary')), findsNothing);
    await tester.tap(find.byKey(const Key('trial_continue')));
    await tester.pumpAndSettle();
    expect(api.posted?['sourcePackageId'], 'paid');
  });

  testWidgets('no packages set up: the desk will explain, no button', (tester) async {
    await _pump(tester, templates: const []);
    expect(find.byKey(const Key('trial_no_packages')), findsOneWidget);
    expect(find.byKey(const Key('trial_continue')), findsNothing);
  });
}
