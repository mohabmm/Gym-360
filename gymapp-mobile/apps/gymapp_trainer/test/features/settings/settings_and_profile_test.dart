import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

Future<TestApiClient> _open(WidgetTester tester, Widget page) async {
  final t = buildTestApiClient();
  t.adapter
    ..onGet(ApiEndpoints.notificationPreferences, respond: (_) => t.adapter.ok({'preferences': <Object>[]}))
    ..onPut(ApiEndpoints.notificationPreferences, respond: (_) => t.adapter.noContent());
  final container = (await tester.runAsync(() => signedInCoach(t, overrides: [
        testModeProvider.overrideWith((ref) => false),
        themeModeProvider.overrideWith((ref) => ThemeMode.light),
        isFeatureEnabledProvider.overrideWith((ref, flag) => true),
      ])))!;
  addTearDown(container.dispose);
  await pumpCoachPage(tester, container, page);
  return t;
}

void main() {
  // Settings had switches of its own that were saved on the phone, where nothing read them.
  testWidgets('both notification switches in Settings are saved on the server', (tester) async {
    final t = await _open(tester, const SettingsScreen());

    for (final title in const ['Booking Notifications', 'Message Notifications']) {
      final tile = find.ancestor(of: find.text(title), matching: find.byType(ListTile));
      await tapAndSettle(tester, find.descendant(of: tile, matching: find.byType(Switch)));
    }

    final saved = [
      for (final put in t.adapter.recorded.where((r) => r.method == 'PUT'))
        for (final type in put.bodyAsMap!['preferences'] as List) ((type as Map)['notificationType'], type['pushEnabled']),
    ];
    expect(saved, [('SessionReminder', false), ('Message', false)]);
  });

  // The badge on the picture did nothing when tapped: the app has no photo upload.
  testWidgets('the profile picture has no camera badge', (tester) async {
    await _open(tester, const ProfileScreen());

    expect(find.byType(AvatarWidget), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt), findsNothing);
  });
}
