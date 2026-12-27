import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../integration/helpers/coach_page.dart';
import '../integration/helpers/signed_in_coach.dart';
import '../integration/helpers/test_api_client.dart';
import '../phone/phone_harness.dart';

/// The phone's share sheet.
class _ShareSheet extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

void main() {
  // The app promised "your data will be sent via email" and threw away what the server sent.
  testWidgets('a coach who asks for their data gets the file, not a promise of an email', (tester) async {
    final sheet = _ShareSheet();
    SharePlatform.instance = sheet;
    final t = buildTestApiClient();
    t.adapter.onGet(ApiEndpoints.myData, respond: (_) => t.adapter.ok({'name': 'Omar'}));
    final coach = (await tester.runAsync(() => signedInCoach(t, overrides: [
          featureFlagServiceProvider.overrideWithValue(PtFlags()),
          testModeProvider.overrideWith((ref) => false),
          themeModeProvider.overrideWith((ref) => ThemeMode.light),
        ])))!;
    addTearDown(coach.dispose);
    await pumpCoachPage(tester, coach, const SettingsScreen());

    await tapAndSettle(tester, find.text('Download My Data'));

    expect(utf8.decode(await sheet.shared.single.files!.single.readAsBytes()), contains('"name": "Omar"'));
    expect(find.textContaining('email'), findsNothing);
  });
}
