import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/widgets/pt_desk_home.dart';

class _Flags implements FeatureFlagService {
  @override
  FeatureFlags get current {
    final defaults = FeatureFlags.ptDefaults();
    return FeatureFlags(
      values: {
        ...defaults.values,
        FeatureFlagKeys.ptPackages: true,
        FeatureFlagKeys.ptTrialEndAlerts: true,
        FeatureFlagKeys.ptPackageInterest: true,
        FeatureFlagKeys.ptDualSessionLogging: true,
        FeatureFlagKeys.ptOwnerDashboard: false,
      },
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

class _Auth extends AuthNotifier {
  final String role;
  _Auth(this.role);

  @override
  Future<AuthState> build() async => AuthState(status: AuthStatus.authenticated, currentGymId: 'g-1', staffRole: role);
}

/// The desk home's "Assign a trial or package" opened the plain member list; a walk-in had no
/// direct way in.
Future<void> _pump(WidgetTester tester, {String role = 'receptionist', String locale = 'ar'}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(_Flags()),
      authProvider.overrideWith(() => _Auth(role)),
      // Every count fails to load.
      notConvertedTrialsProvider.overrideWith((ref) async => throw Exception('down')),
      pendingInterestsProvider.overrideWith((ref) async => throw Exception('down')),
      disputedSessionsProvider.overrideWith((ref) async => throw Exception('down')),
    ],
    child: MaterialApp.router(
      routerConfig: GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => const PtDeskHome()),
        GoRoute(path: RoutePaths.addMember, builder: (_, __) => const Scaffold(body: Text('add member form'))),
        GoRoute(path: RoutePaths.members, builder: (_, __) => const Scaffold(body: Text('members list'))),
      ]),
      locale: Locale(locale),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"New member" is the first action and opens the Add Member form', (tester) async {
    await _pump(tester);

    final newMember = find.byKey(const ValueKey('desk-new-member'));
    expect(find.descendant(of: newMember, matching: find.text('عضو جديد')), findsOneWidget);
    expect(tester.getTopLeft(newMember).dy, lessThan(tester.getTopLeft(find.text('تعيين تجربة أو باقة')).dy));

    await tester.tap(newMember);
    await tester.pumpAndSettle();
    expect(find.text('add member form'), findsOneWidget);
  });

  // It looked for a Flutter Badge, which the count never was: it passed with any number shown.
  testWidgets('the assign tile stays, and follow-up tiles stay visible without a number when counts fail', (tester) async {
    await _pump(tester, locale: 'en');

    expect(find.text('Assign a trial or package'), findsOneWidget);
    expect(find.text('Interested in a package'), findsOneWidget);
    expect(find.text('Finished trial, not converted'), findsOneWidget);
    expect(find.text('Sessions to review'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+$')), findsNothing, reason: 'a failed count must not read as a number');
  });

  testWidgets('a role that cannot add members gets no "New member" action', (tester) async {
    await _pump(tester, role: 'unknown');

    expect(find.byKey(const ValueKey('desk-new-member')), findsNothing);
  });
}
