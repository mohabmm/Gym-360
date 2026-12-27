import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';

import '../../phone/phone_harness.dart';

/// Finding a client by name, typed the way people type on a phone in the gym.
const _names = [('أحمد', 'مصطفى'), ('منة', 'علي'), ('Mona', 'Ali')];

final _clients = [
  for (final (first, last) in _names)
    ClientSummary(user: UserModel(id: '$first $last', email: '$last@test.local', firstName: first, lastName: last, role: 'Member')),
];

Future<void> _openClients(WidgetTester tester) => pumpOnPhone(
      tester,
      const ClientRosterScreen(),
      phone: Phone.iphone,
      overrides: [
        clientRosterProvider.overrideWith((ref) async => _clients),
        allClientPackagesProvider.overrideWith((ref) async => const []),
        sessionPlanDaysProvider.overrideWith((ref, id) async => null),
        isFeatureEnabledProvider.overrideWith((ref, flag) => true),
      ],
    );

List<String> _shown() => [
      for (final c in _clients)
        if (find.text(c.user.id).evaluate().isNotEmpty) c.user.id
    ];

void main() {
  for (final (typed, found) in const [
    ('أحمد', ['أحمد مصطفى']),
    ('احمد', ['أحمد مصطفى']),
    ('مصطفي', ['أحمد مصطفى']),
    ('منه', ['منة علي']),
    ('علي ', ['منة علي']),
    ('MONA', ['Mona Ali']),
    ('mona  ali', ['Mona Ali']),
  ]) {
    testWidgets('"$typed" finds ${found.single}', (tester) async {
      await _openClients(tester);

      await tester.enterText(find.byType(TextField), typed);
      await tester.pumpAndSettle();

      expect(_shown(), found);
    });
  }

  testWidgets('a name nobody has says to try another search; clearing it brings everyone back', (tester) async {
    await _openClients(tester);
    await tester.enterText(find.byType(TextField), 'خالد');
    await tester.pumpAndSettle();
    expect(find.text('جرّب بحثًا مختلفًا'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();

    expect(_shown(), hasLength(_clients.length));
  });
}
