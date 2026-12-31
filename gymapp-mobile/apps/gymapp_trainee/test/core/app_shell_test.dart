import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart' show netWorldProvider;
import 'package:gymapp_trainee/core/member_data.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/core/push_tap_navigator.dart';
import 'package:gymapp_trainee/core/router.dart';
import 'package:gymapp_trainee/core/trial_complete_auto_open.dart';
import 'package:gymapp_trainee/main.dart';

import '../../../../packages/gymapp_core/test/support/test_net.dart';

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
      await _openApp(tester, const SizedBox(), [
        for (final MapEntry(key: name, value: kept) in keptAlive.entries) kept.overrideWith((ref) => running.add(name)),
      ]);

      expect(running, contains(what));
    });
  }

  // Calendars, their buttons and the short days under photos were in English on an Arabic phone.
  testWidgets('the calendar and its buttons are in Arabic, with the week from Saturday', (tester) async {
    await _openApp(tester, const Text('page'), [for (final kept in keptAlive.values) kept.overrideWith((ref) {})]);
    await tester.pumpAndSettle();
    final words = MaterialLocalizations.of(tester.element(find.text('page')));

    expect(words.formatShortMonthDay(DateTime(2026, 12, 27)), '27 ديسمبر');
    expect(words.formatFullDate(DateTime(2026, 12, 27)), contains('الأحد'));
    expect(words.okButtonLabel, 'حسنًا');
    expect(words.firstDayOfWeekIndex, DateTime.saturday);
  });
}

/// The whole app in Arabic, with [page] as its only page.
Future<void> _openApp(WidgetTester tester, Widget page, List<Override> overrides) => tester.pumpWidget(ProviderScope(
      overrides: [
        routerProvider.overrideWithValue(GoRouter(routes: [GoRoute(path: '/', builder: (_, __) => page)])),
        localeProvider.overrideWith((ref) => const Locale('ar')),
        themeModeProvider.overrideWith((ref) => ThemeMode.light),
        gymBrandingProvider.overrideWith((ref) async => null),
        netWorldProvider.overrideWithValue(TestNet()),
        brandingHubServiceProvider.overrideWithValue(null),
        trialCompleteAutoOpenProvider.overrideWithValue(null),
        ...overrides,
      ],
      child: const GymAppTrainee(),
    ));
