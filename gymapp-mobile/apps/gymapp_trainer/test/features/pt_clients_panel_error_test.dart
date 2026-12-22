import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';

/// Staging (22 Dec 2026): the coach home said "2 clients" but showed nothing under "My clients",
/// because a failed load of the coach's client packages was hidden. The panel now says the load
/// failed and offers a retry that loads the clients again.
void main() {
  Widget panel(Locale locale) => MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: SingleChildScrollView(child: PtClientsPanel())),
      );

  testWidgets('a failed load shows an error with retry, and retry shows the clients', (tester) async {
    var calls = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        allClientPackagesProvider.overrideWith((ref) async {
          calls++;
          if (calls == 1) throw Exception('network down');
          return const [
            SessionPackageModel(id: 'pkg-1', memberId: 'm-1', memberName: 'Osama Rashad', totalSessions: 3, remainingSessions: 1),
          ];
        }),
        clientNameByIdProvider.overrideWithValue(const {}),
        isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      ],
      child: panel(const Locale('en')),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('pt-clients-error')), findsOneWidget);
    expect(find.text('Could not load your clients.'), findsOneWidget);
    expect(find.text('Osama Rashad'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.byKey(const ValueKey('pt-clients-error')), findsNothing);
    expect(find.text('Osama Rashad'), findsOneWidget);
  });

  testWidgets('the error reads in Arabic for an Arabic coach', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        allClientPackagesProvider.overrideWith((ref) async => throw Exception('network down')),
        clientNameByIdProvider.overrideWithValue(const {}),
        isFeatureEnabledProvider.overrideWith((ref, flag) => false),
      ],
      child: panel(const Locale('ar')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('ماقدرناش نجيب عملاءك.'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
  });
}
