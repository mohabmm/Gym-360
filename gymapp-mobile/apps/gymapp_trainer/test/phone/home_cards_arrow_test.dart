import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/plans/data/coach_overview.dart';
import 'package:gymapp_trainer/features/plans/presentation/no_plan_clients_card.dart';
import 'package:gymapp_trainer/features/plans/presentation/quiet_clients_card.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/finished_packages.dart';

import 'phone_harness.dart';

/// Before: three cards on the coach's home swapped the arrow to `chevron_left` in Arabic. That
/// icon already flips on right-to-left screens, so the arrow pointed right, away from where the
/// tap goes. They now use the same self-flipping arrow as the rest of the app.
const _finished =
    SessionPackageModel(id: 'p9', memberId: 'm9', memberName: longClientName, totalSessions: 24, remainingSessions: 0, status: 'Exhausted');

const _overview = CoachPlanOverview(clients: [
  CoachClientPlan(traineeId: 'm1', planId: 'p', planName: 'Full body', daysSince: 6, isInactive: true),
  CoachClientPlan(traineeId: 'm2'),
]);

List<Override> _home() => [
      allClientPackagesProvider.overrideWith((ref) async => const [_finished]),
      clientNameByIdProvider.overrideWithValue(const {}),
      coachPlanOverviewProvider.overrideWith((ref) async => _overview),
    ];

const _cards = Scaffold(
  body: SingleChildScrollView(
    padding: EdgeInsets.all(16),
    child: Column(children: [QuietClientsCard(), NoPlanClientsCard(), FinishedPackagesPanel()]),
  ),
);

void main() {
  testWidgets('Arabic home cards use the arrow that flips by itself, and fit a small phone', (tester) async {
    await pumpOnPhone(tester, _cards, overrides: _home());

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(3));
    expect(find.byIcon(Icons.chevron_left), findsNothing);
  });

  testWidgets('the nudge and no-plan cards count clients in correct Arabic', (tester) async {
    await pumpOnPhone(tester, _cards, overrides: _home());

    expect(find.text('عميل محتاج متابعة'), findsOneWidget);
    expect(find.text('عميل من غير خطة'), findsOneWidget);
    expect(find.text('خلّص 24 حصة'), findsOneWidget);
  });
}
