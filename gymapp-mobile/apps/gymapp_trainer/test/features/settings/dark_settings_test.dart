import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/settings/presentation/screens/settings_screen.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/signed_in_coach.dart';
import '../../integration/helpers/test_api_client.dart';

/// The titles in Settings were the gym's dark red on the dark page: about 2.5 to 1.
void main() {
  testWidgets('the titles in Settings can be read on a dark page', (tester) async {
    final t = buildTestApiClient();
    final container = (await tester.runAsync(() => signedInCoach(t, overrides: [
          testModeProvider.overrideWith((ref) => false),
          themeModeProvider.overrideWith((ref) => ThemeMode.dark),
          isFeatureEnabledProvider.overrideWith((ref, flag) => false),
        ])))!;
    addTearDown(container.dispose);
    await pumpCoachPage(
      tester,
      container,
      Builder(builder: (context) => Theme(data: ThemeData(colorScheme: const ColorScheme.dark(primary: AppColors.primary)), child: const SettingsScreen())),
    );

    final title = tester.widget<Text>(find.text('Appearance')).style!.color!;
    expect(_contrast(title, AppColors.backgroundDark), greaterThan(4.5));
  });
}

double _contrast(Color words, Color page) => (words.computeLuminance() + 0.05) / (page.computeLuminance() + 0.05);
