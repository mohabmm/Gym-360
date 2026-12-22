import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/widgets/session_packages_section.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

class _FakeFlags implements FeatureFlagService {
  final FeatureFlags flags;
  _FakeFlags(this.flags);

  @override
  FeatureFlags get current => flags;
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => flags;
  @override
  Future<FeatureFlags> refresh() async => flags;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

SessionPackageModel _package({
  String id = 'p1',
  String? name = '12 Sessions',
  int total = 12,
  int left = 8,
  String status = 'Active',
  bool trial = false,
}) =>
    SessionPackageModel(
      id: id,
      trainerId: 't1',
      trainerName: 'Bassem',
      packageName: name,
      totalSessions: total,
      remainingSessions: left,
      status: status,
      isTrial: trial,
    );

Widget _host(List<SessionPackageModel> packages, {FeatureFlags? flags, Locale locale = const Locale('en')}) => ProviderScope(
      overrides: [
        featureFlagServiceProvider.overrideWithValue(_FakeFlags(flags ?? FeatureFlags.ptDefaults())),
        allPackagesProvider.overrideWith((ref) async => packages),
        myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Scaffold(body: SingleChildScrollView(child: SessionPackagesSection())),
      ),
    );

void main() {
  testWidgets('a running package shows what is left and who the coach is', (tester) async {
    await tester.pumpWidget(_host([_package()]));
    await tester.pumpAndSettle();

    expect(find.text('12 Sessions'), findsOneWidget);
    expect(find.text('With Coach Bassem'), findsOneWidget);
    expect(find.text('8 of 12 sessions left'), findsOneWidget);
    expect(find.byKey(const Key('no_running_package')), findsNothing);
    expect(find.text('Renew with Coach Bassem'), findsNothing);
  });

  testWidgets('a low paid package offers to renew right on its card', (tester) async {
    await tester.pumpWidget(_host([_package(left: 2)]));
    await tester.pumpAndSettle();

    expect(find.text('Renew with Coach Bassem'), findsOneWidget);
  });

  testWidgets('a finished package is not a dead end: the renew step leads, the package stays as history', (tester) async {
    await tester.pumpWidget(_host([_package(id: 'old', left: 0, status: 'Exhausted')]));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('no_running_package')), findsOneWidget);
    expect(find.text('No running package'), findsOneWidget);
    expect(find.text('Renew with Coach Bassem'), findsOneWidget);
    expect(find.text('Past packages'), findsOneWidget);
    expect(find.byKey(const Key('past_package_old')), findsOneWidget);
    expect(find.text('Finished'), findsOneWidget);
  });

  testWidgets('with renew requests off the member is sent to the desk', (tester) async {
    final flags = FeatureFlags(
      values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: k != FeatureFlagKeys.ptPackageInterest},
      preset: 'pt_module',
      origin: FeatureFlagsOrigin.server,
    );
    await tester.pumpWidget(_host([_package(id: 'old', left: 0, status: 'Exhausted')], flags: flags));
    await tester.pumpAndSettle();

    expect(find.text('Renew your package at the desk.'), findsOneWidget);
    expect(find.text('Renew with Coach Bassem'), findsNothing);
  });

  testWidgets('a member with no package yet is told what happens next', (tester) async {
    await tester.pumpWidget(_host(const [], locale: const Locale('ar')));
    await tester.pumpAndSettle();

    expect(find.text('لسه مفيش باقة'), findsOneWidget);
    expect(find.textContaining('الاستقبال'), findsOneWidget);
    expect(find.text('باقات سابقة'), findsNothing);
  });

  testWidgets('a trial is named as a free trial', (tester) async {
    await tester.pumpWidget(_host([_package(name: null, total: 3, left: 2, trial: true)]));
    await tester.pumpAndSettle();

    expect(find.text('Free trial'), findsNWidgets(2));
    expect(find.text('2 of 3 sessions left'), findsOneWidget);
  });
}
