import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/settings/data/notification_prefs.dart';
import 'package:gymapp_trainer/features/settings/presentation/widgets/notification_switch.dart';

import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// The notification switches in Settings were saved on the phone only, so the server kept
/// pushing whatever the coach had switched off. They are now read from and saved on the server.
void main() {
  late TestApiClient t;
  var saveFails = false;

  /// The server: booking pushes already off, quiet hours set from another place.
  void server() {
    t = buildTestApiClient();
    saveFails = false;
    t.adapter
      ..onGet(ApiEndpoints.notificationPreferences,
          respond: (_) => t.adapter.ok({
                'userId': kTrainerId,
                'gymId': kGymId,
                'preferences': [
                  {'notificationType': 'SessionReminder', 'pushEnabled': false, 'inAppEnabled': true},
                ],
                'quietHoursStart': '22:00:00',
                'quietHoursEnd': '07:00:00',
              }))
      ..onPut(ApiEndpoints.notificationPreferences,
          respond: (_) => saveFails ? t.adapter.error(500, code: 'SERVER') : t.adapter.noContent());
  }

  Map<String, dynamic> saved() => t.adapter.recorded.lastWhere((r) => r.method == 'PUT').bodyAsMap!;

  Future<ProviderContainer> switchesOn(WidgetTester tester) async {
    server();
    final container = (await tester.runAsync(() => signedInCoach(t)))!;
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            NotificationSwitch(key: ValueKey('bookings'), kind: CoachNotification.bookings),
            NotificationSwitch(key: ValueKey('messages'), kind: CoachNotification.messages),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  bool isOn(WidgetTester tester, String key) =>
      tester.widget<Switch>(find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Switch))).value;

  testWidgets('the switches show what the server has and save a change there', (tester) async {
    await switchesOn(tester);
    expect((isOn(tester, 'bookings'), isOn(tester, 'messages')), (false, true));

    await tester.tap(find.byKey(const ValueKey('messages')));
    await tester.pumpAndSettle();

    expect(isOn(tester, 'messages'), isFalse);
    expect(saved()['preferences'], [
      {'notificationType': 'Message', 'pushEnabled': false, 'inAppEnabled': true},
    ]);
    expect((saved()['quietHoursStart'], saved()['quietHoursEnd']), ('22:00:00', '07:00:00'),
        reason: 'a save replaces the quiet hours, so they are sent back as they were');
  });

  testWidgets('a switch goes back and says so when saving fails', (tester) async {
    await switchesOn(tester);
    saveFails = true;

    await tester.tap(find.byKey(const ValueKey('messages')));
    await tester.pumpAndSettle();

    expect(isOn(tester, 'messages'), isTrue);
    expect(find.text('Could not save the setting. Try again.'), findsOneWidget);
  });
}
