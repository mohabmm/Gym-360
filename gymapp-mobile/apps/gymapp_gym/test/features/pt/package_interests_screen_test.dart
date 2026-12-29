import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:gymapp_gym/core/contact_buttons.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/package_interests_screen.dart';

void main() {
  leadTests();
  group('whatsAppUri', () {
    test('local Egyptian mobile gets the 20 country code', () {
      expect(whatsAppUri('010 1234 5678').toString(), 'https://wa.me/201012345678');
    });

    test('international format keeps its digits', () {
      expect(whatsAppUri('+20 101 234 5678').toString(), 'https://wa.me/201012345678');
    });
  });
}

void leadTests() {
  PackageInterestLead lead({int? requested, String? name}) => PackageInterestLead(
        id: 'l1',
        memberId: 'm1',
        memberName: 'Mona Ali',
        trainerId: 'c1',
        trainerName: 'Omar',
        source: 'TrialFollowUp',
        recommendedSessions: 8,
        requestedSessions: requested,
        requestedPackageName: name,
        state: 'pending',
        createdAt: DateTime(2026, 12, 2, 22),
      );

  setUpAll(() => initializeDateFormatting('en'));

  Future<void> pump(WidgetTester tester, PackageInterestLead l) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [pendingInterestsProvider.overrideWith((ref) async => [l])],
      child: const MaterialApp(locale: Locale('en'), home: PackageInterestsScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a lead with a picked package shows what the member wants', (tester) async {
    await pump(tester, lead(requested: 16, name: '16 sessions'));
    expect(find.textContaining('Wants 16 sessions (16 sessions)'), findsOneWidget);
  });

  testWidgets('the hour the member asked at is written 10:00 PM, not 22:00', (tester) async {
    await pump(tester, lead());
    expect(find.textContaining('10:00'), findsOneWidget);
    expect(find.textContaining('22:00'), findsNothing);
  });

  testWidgets('without a pick the coach-recommended size shows', (tester) async {
    await pump(tester, lead());
    expect(find.textContaining('After trial · 8 sessions'), findsOneWidget);
    expect(find.textContaining('Wants'), findsNothing);
  });
}
