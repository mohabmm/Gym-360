import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/revenue/presentation/screens/client_packages_screen.dart';

import '../../phone/phone_harness.dart';

/// "Client packages" in the coach's More tab: whose package it is, what is left, and its state.
Future<void> _open(WidgetTester tester, SessionPackageModel package) => pumpOnPhone(
      tester,
      const ClientPackagesScreen(),
      phone: Phone.iphone,
      overrides: [
        allClientPackagesProvider.overrideWith((ref) async => [package]),
        clientNameByIdProvider.overrideWithValue(const {'mona': 'منى علي'}),
      ],
    );

SessionPackageModel _package(int left, {String status = 'Active', String? name}) =>
    SessionPackageModel(id: 'p', memberId: 'mona', memberName: name, totalSessions: 12, remainingSessions: left, status: status);

double? _bar(WidgetTester tester) => tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value;

void main() {
  for (final (left, status, label, isLow) in const [
    (8, 'Active', 'نشط', false),
    (3, 'Active', 'نشط', true),
    (0, 'Exhausted', 'خلصت', false),
    (5, 'Expired', 'منتهي', false),
  ]) {
    testWidgets('$left of 12 left, $status, reads «$label»${isLow ? ' and low' : ''}', (tester) async {
      await _open(tester, _package(left, status: status));

      expect(find.text('متبقي $left من 12'), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      expect(find.text('قرّبت تخلص'), isLow ? findsOneWidget : findsNothing);
      expect(_bar(tester), closeTo(left / 12, 0.001));
    });
  }

  for (final sent in [null, '']) {
    testWidgets("the client's name comes from the clients list when the package has ${sent == null ? 'none' : 'an empty one'}",
        (tester) async {
      await _open(tester, _package(8, name: sent));

      expect(find.text('منى علي'), findsOneWidget);
    });
  }
}
