import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/profile_screen.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

typedef _Open = Future<void> Function(WidgetTester tester, ProviderContainer container, Widget page);

Future<TestApiClient> _open(WidgetTester tester, Widget page, {_Open show = pumpCoachPage}) async {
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
  await show(tester, container, page);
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

  group('leaving the profile page', () {
    const question = 'Leave without saving?';

    Future<TestApiClient> openProfile(WidgetTester tester) async {
      final t = await _open(tester, const ProfileScreen(), show: openCoachPage);
      t.adapter.onPut(ApiEndpoints.profile, respond: (_) => t.adapter.noContent());
      return t;
    }

    Future<void> back(WidgetTester tester) => tapAndSettle(tester, find.byType(BackButton));

    testWidgets('with a changed name it asks first', (tester) async {
      await openProfile(tester);
      await fillFields(tester, {'First Name': 'Karim'});
      await tester.pump();
      await back(tester);
      expect(find.text(question), findsOneWidget);

      await tapAndSettle(tester, find.text('Leave'));
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('with nothing changed, or after saving, it just leaves', (tester) async {
      await openProfile(tester);
      await fillFields(tester, {'First Name': 'Karim'});
      await tapAndSettle(tester, find.text('Save'));
      await back(tester);
      expect(find.text(question), findsNothing);
      expect(find.text('open'), findsOneWidget);

      await tapAndSettle(tester, find.text('open'));
      await back(tester);
      expect(find.text(question), findsNothing);
    });
  });

  // The badge on the picture did nothing when tapped: the app has no photo upload.
  testWidgets('the profile picture has no camera badge', (tester) async {
    await _open(tester, const ProfileScreen());

    expect(find.byType(AvatarWidget), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt), findsNothing);
  });
}
