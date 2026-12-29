import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/widgets/session_packages_section.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../home/journey_fixtures.dart';

Future<void> _show(WidgetTester tester, List<SessionPackageModel> packages, {FakeFlags? flags, String locale = 'en'}) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      featureFlagServiceProvider.overrideWithValue(flags ?? FakeFlags()),
      allPackagesProvider.overrideWith((ref) async => packages),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
    ],
    child: MaterialApp(
      locale: Locale(locale),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Scaffold(body: SingleChildScrollView(child: SessionPackagesSection())),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a failed load shows why, with a retry', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        allPackagesProvider.overrideWith((ref) async => throw const ApiException(message: 'Gym not found', errorCode: 'GYM_NOT_FOUND')),
      ],
      child: const MaterialApp(home: Scaffold(body: SessionPackagesSection())),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining("Couldn't load your packages"), findsOneWidget);
    // Plain words only: neither the server's own sentence nor its code (A-11).
    expect(find.textContaining('Something went wrong. Please try again in a bit.'), findsOneWidget);
    expect(find.textContaining('GYM_NOT_FOUND'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  group('running packages', _runningTests);
  group('no running package', _finishedTests);
}

void _runningTests() {
  testWidgets('shows what is left and who the coach is', (tester) async {
    await _show(tester, [runningPackage]);

    expectTexts(['12 Sessions', 'With Coach Bassem', '8 of 12 sessions left']);
    expectNoKeys(['no_running_package']);
    expect(find.text('Renew with Coach Bassem'), findsNothing);
  });

  testWidgets('a low paid package offers to renew right on its card', (tester) async {
    await _show(tester, [lowPackage]);

    expectTexts(['2 of 12 sessions left', 'Renew with Coach Bassem']);
  });

  testWidgets('a trial is named as a free trial', (tester) async {
    await _show(tester, [finishedTrial.copyWith(remainingSessions: 2, status: 'Active')]);

    expect(find.text('Free trial'), findsNWidgets(2));
    expectTexts(['2 of 3 sessions left']);
  });
}

void _finishedTests() {
  testWidgets('a finished package is not a dead end: the renew step leads', (tester) async {
    await _show(tester, [finishedPackage]);

    expectKeys(['no_running_package']);
    expectTexts(['No running package', 'Renew with Coach Bassem']);
  });

  testWidgets('the renew step names the most recent package and coach, not the oldest', (tester) async {
    await _show(tester, [
      boughtPackage('spring', coach: 'Omar', at: DateTime(2026, 3, 1)),
      boughtPackage('autumn', at: DateTime(2026, 9, 1)),
    ]);

    expect(find.text('Renew with Coach Bassem'), findsOneWidget);
    expect(find.text('Renew with Coach Omar'), findsNothing);
  });

  testWidgets('the renew step names the package they paid for, not a free trial given after it', (tester) async {
    await _show(tester, [
      boughtPackage('spring', coach: 'Omar', at: DateTime(2026, 3, 1)),
      finishedTrial.copyWith(assignedAt: DateTime(2026, 9, 1)),
    ]);

    expect(find.text('Renew with Coach Omar'), findsOneWidget);
  });

  testWidgets('the finished package stays as history', (tester) async {
    await _show(tester, [finishedPackage]);

    expectTexts(['Past packages', 'Finished']);
    expectKeys(['past_package_old']);
  });

  testWidgets('with renew requests off the member is sent to the desk', (tester) async {
    await _show(tester, [finishedPackage], flags: FakeFlags.without(FeatureFlagKeys.ptPackageInterest));

    expectTexts(['Renew your package at the desk.']);
    expect(find.text('Renew with Coach Bassem'), findsNothing);
  });

  testWidgets('a member with no package yet is told what happens next', (tester) async {
    await _show(tester, const [], locale: 'ar');

    expectTexts(['لسه مفيش باقة']);
    expect(find.textContaining('الاستقبال'), findsOneWidget);
    expect(find.text('باقات سابقة'), findsNothing);
  });
}
