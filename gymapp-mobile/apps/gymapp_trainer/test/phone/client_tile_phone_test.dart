import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/clients/presentation/providers/client_providers.dart';
import 'package:gymapp_trainer/features/clients/presentation/screens/client_roster_screen.dart';
import 'package:gymapp_trainer/features/plans/data/session_plan_days.dart';
import 'package:gymapp_trainer/features/revenue/presentation/providers/revenue_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/pt_coach_widgets.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/sent_trial_plans.dart';

import 'phone_harness.dart';

/// Before: on a 360-wide Android (and any phone with large text) the client row on the coach's
/// home and in "Clients" ran off the card: the name was squeezed to nothing beside "Send plan"
/// and "Log session". Now the actions drop under the name when they do not fit beside it.
const _lastFreeSession =
    SessionPackageModel(id: 'p1', memberId: 'm1', memberName: longClientName, totalSessions: 3, remainingSessions: 1, isTrial: true);
const _paid = SessionPackageModel(id: 'p2', memberId: 'm2', memberName: 'Mohab Magdy', totalSessions: 12, remainingSessions: 8);

const _client = ClientSummary(
  user: UserModel(id: 'm1', email: 'a@b.c', firstName: 'عبدالرحمن محمد', lastName: 'عبدالعزيز الشرقاوي', role: 'Member'),
);

List<Override> _coach() => [
      allClientPackagesProvider.overrideWith((ref) async => const [_lastFreeSession, _paid]),
      sentTrialPlansProvider.overrideWith((ref) async => const {}),
      clientRosterProvider.overrideWith((ref) async => const [_client]),
      isFeatureEnabledProvider.overrideWith((ref, flag) => true),
      sessionPlanDaysProvider.overrideWith((ref, id) async => null),
    ];

const _homePanel = Scaffold(body: SingleChildScrollView(padding: EdgeInsets.all(16), child: PtClientsPanel()));

void main() {
  for (final phone in const [Phone(), Phone.android, Phone.iphone]) {
    final where = '${phone.size.width.toInt()} wide, text x${phone.textScale}';

    testWidgets('home: a trial client on the last free session fits ($where)', (tester) async {
      await pumpOnPhone(tester, _homePanel, phone: phone, overrides: _coach());

      expect(tester.takeException(), isNull);
      expect(find.text('أرسل الخطة'), findsOneWidget);
      expect(find.text('سجّل حصة'), findsNWidgets(2));
    });

    testWidgets('clients list: name, sessions left and both actions fit ($where)', (tester) async {
      await pumpOnPhone(tester, const ClientRosterScreen(), phone: phone, overrides: _coach());

      expect(tester.takeException(), isNull);
      expect(find.text('متبقي 1 من 3'), findsOneWidget);
    });
  }

  testWidgets('each client shows a bar of the sessions left', (tester) async {
    await pumpOnPhone(tester, _homePanel, phone: Phone.iphone, overrides: _coach());

    final bars = tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).map((b) => b.value);
    expect(bars, [closeTo(1 / 3, 0.001), closeTo(8 / 12, 0.001)]);
  });
}
