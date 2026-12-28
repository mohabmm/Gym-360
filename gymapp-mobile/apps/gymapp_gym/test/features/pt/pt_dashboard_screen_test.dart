import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/pt/presentation/providers/pt_providers.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/pt_dashboard_screen.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';

/// The owner opens the PT dashboard to see how many packages each coach sold. That number
/// used to be split over two small labels ("new" and "renewals") the owner had to add up.
void main() {
  group('packages sold', () {
    test('a coach sold the new packages plus the renewals', () {
      final row = PtCoachRow.fromJson(const {'trainerId': 'c', 'trainerName': 'Coach', 'renewals': 2, 'newPaidPackages': 3});

      expect(row.packagesSold, 5);
    });

    test('the gym total adds both kinds too', () {
      expect(deskNumbers().totals.packagesSold, 26);
    });

    test('a server answer without the numbers reads as nothing sold', () {
      expect(PtCoachRow.fromJson(const {}).packagesSold, 0);
    });
  });

  group('period', () {
    final now = DateTime(2026, 12, 25, 9, 30);

    test('"this month" starts on the 1st at midnight, on the device clock', () {
      expect(ptPeriodStart(ptThisMonth, now), DateTime(2026, 12));
    });

    test('a number of days ends with today and starts at midnight', () {
      expect(ptPeriodStart(30, now), DateTime(2026, 11, 26));
    });
  });

  group('screen', () {
    final asked = <int>[];
    final overrides = <Override>[
      ptDashboardProvider.overrideWith((ref, days) async {
        asked.add(days);
        return deskNumbers();
      }),
    ];

    setUp(asked.clear);

    testWidgets('shows one sold number per coach, and what it is made of', (tester) async {
      await pumpOnPhone(tester, const PtDashboardScreen(), overrides: overrides, phone: const PhoneSetup(size: bigPhone, textScale: 1));

      expect(find.text('كل مدرب باع كام باقة'), findsOneWidget);
      // Gym total tile: 14 new + 12 renewals.
      expect(find.text('26'), findsNWidgets(2)); // the total tile and the one selling coach
      expect(find.text('منها تجديد: 12'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('جديدة: 14'), 200);
      expect(find.text('تجديدات: 12'), findsOneWidget);
      final sold = tester.widgetList<Text>(find.byKey(const ValueKey('coach-packages-sold'))).map((t) => t.data).toList();
      expect(sold.first, '26');
    });

    testWidgets('a coach who sold nothing still shows, with a zero', (tester) async {
      await pumpOnPhone(tester, const PtDashboardScreen(), overrides: overrides, phone: const PhoneSetup(size: bigPhone, textScale: 1));

      await tester.scrollUntilVisible(find.text('حصص: 7'), 200);
      final sold = tester.widgetList<Text>(find.byKey(const ValueKey('coach-packages-sold'))).map((t) => t.data).toList();

      expect(sold, contains('0'));
      expect(find.text('جديدة: 0'), findsOneWidget);
    });

    testWidgets('trial numbers show only for a coach who had trials finish', (tester) async {
      await pumpOnPhone(tester, const PtDashboardScreen(), overrides: overrides, phone: const PhoneSetup(size: Size(390, 1600), textScale: 1));

      expect(find.text('اشتركوا بعد التجربة: 6 من 9'), findsOneWidget);
      expect(find.textContaining('0 من 0'), findsNothing);
    });

    testWidgets('opens on the last 30 days and "this month" asks for the month so far', (tester) async {
      await pumpOnPhone(tester, const PtDashboardScreen(), overrides: overrides);
      expect(asked, [30]);

      await tester.tap(find.text('الشهر ده'));
      await tester.pumpAndSettle();

      expect(asked, [30, ptThisMonth]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('says in English what the number counts', (tester) async {
      await pumpOnPhone(tester, const PtDashboardScreen(),
          overrides: overrides, phone: const PhoneSetup(size: bigPhone, textScale: 1, locale: 'en'));

      expect(find.text('Packages sold by coach'), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);
      expect(find.text('Packages sold'), findsWidgets);
    });
  });
}
