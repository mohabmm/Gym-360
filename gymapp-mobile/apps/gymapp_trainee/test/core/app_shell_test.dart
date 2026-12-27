import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/push_tap_navigator.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/core/trial_complete_auto_open.dart';
import 'package:gymapp_trainee/main.dart';

/// What the app keeps running for as long as it is open. Each works only while the app shell
/// holds it: left out there, its own tests still pass and the member gets the old bug back.
void main() {
  final running = <String>{};
  final keptAlive = {
    'reload on coming back or on a push': refreshOnReturnProvider,
    "drop the last member's data": memberDataResetProvider,
    'open and reload what a tapped push is about': pushTapNavigatorProvider,
  };

  for (final what in keptAlive.keys) {
    testWidgets('the app shell keeps this running: $what', (tester) async {
      running.clear();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          routerProvider.overrideWithValue(GoRouter(routes: [GoRoute(path: '/', builder: (_, __) => const SizedBox())])),
          localeProvider.overrideWith((ref) => const Locale('ar')),
          themeModeProvider.overrideWith((ref) => ThemeMode.light),
          gymBrandingProvider.overrideWith((ref) async => null),
          brandingHubServiceProvider.overrideWithValue(null),
          trialCompleteAutoOpenProvider.overrideWithValue(null),
          for (final MapEntry(key: name, value: kept) in keptAlive.entries) kept.overrideWith((ref) => running.add(name)),
        ],
        child: const GymAppTrainee(),
      ));

      expect(running, contains(what));
    });
  }
}
