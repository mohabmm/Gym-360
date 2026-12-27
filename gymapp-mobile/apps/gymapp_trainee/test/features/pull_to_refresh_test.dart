import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/checkin/presentation/providers/checkin_providers.dart';
import 'package:gymapp_trainee/features/checkin/presentation/screens/checkin_screen.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/screens/membership_screen.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/providers/nutrition_providers.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/screens/nutrition_log_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/widgets/pt_conversion_widgets.dart';

import '../phone/phone_harness.dart';

/// A screen with pull-to-refresh and the request that pull must send again.
class _Pullable {
  final String name;
  final Widget screen;

  /// Overrides the screen's main request: every call waits for what [called] returns.
  final Override Function(FutureOr<void> Function() called) counted;
  final List<Override> others;

  const _Pullable(this.name, this.screen, this.counted, [this.others = const []]);
}

final _screens = [
  _Pullable(
    'My packages',
    const MembershipScreen(),
    (called) => allPackagesProvider.overrideWith((ref) async {
      await called();
      return const <SessionPackageModel>[];
    }),
    [
      activePackagesProvider.overrideWith((ref) async => const <SessionPackageModel>[]),
      myPackageInterestProvider.overrideWith((ref) async => MyPackageInterest.none),
    ],
  ),
  _Pullable(
    'Check-in',
    const CheckInScreen(),
    (called) => checkInHistoryProvider.overrideWith((ref) async {
      await called();
      return const <CheckInModel>[];
    }),
  ),
  _Pullable(
    'Nutrition log',
    const NutritionLogScreen(),
    (called) => foodLogProvider.overrideWith((ref) async {
      await called();
      return FoodLogModel(id: 'log', userId: 'm1', date: DateTime(2026, 12, 26), entries: const []);
    }),
  ),
];

/// Shows [pullable] with its first load done; [called] runs on every request.
Future<void> _open(WidgetTester tester, _Pullable pullable, FutureOr<void> Function() called) =>
    PhoneScene(pullable.screen, overrides: [
      authProvider.overrideWith(SignedInMember.new),
      pullable.counted(called),
      ...pullable.others,
    ]).show(tester, Phone.iphone);

Future<void> _pull(WidgetTester tester) => tester.drag(find.byType(CustomScrollView), const Offset(0, 400));

void main() {
  // These screens hold little, so their lists did not scroll and the pull never started; and
  // the spinner used to close before anything was asked again.
  for (final pullable in _screens) {
    testWidgets('pulling down on ${pullable.name} asks the server again, even when the list is short', (tester) async {
      var calls = 0;
      await _open(tester, pullable, () => calls++);
      expect(calls, 1);

      await _pull(tester);
      await tester.pumpAndSettle();

      expect(calls, 2);
    });

    testWidgets('the spinner on ${pullable.name} stays until the fresh data is there', (tester) async {
      Completer<void>? answer;
      await _open(tester, pullable, () => answer?.future);

      answer = Completer<void>();
      await _pull(tester);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(RefreshProgressIndicator), findsOneWidget, reason: 'the server has not answered yet');

      answer.complete();
      await tester.pumpAndSettle();
      expect(find.byType(RefreshProgressIndicator), findsNothing);
    });
  }
}
