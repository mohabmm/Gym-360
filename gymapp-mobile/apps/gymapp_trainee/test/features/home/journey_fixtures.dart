import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A running paid package with coach Bassem: 8 of 12 sessions left. Vary it with `copyWith`.
const runningPackage = SessionPackageModel(
  id: 'p1',
  trainerId: 't1',
  trainerName: 'Bassem',
  packageName: '12 Sessions',
  totalSessions: 12,
  remainingSessions: 8,
);

/// The same package almost used up.
final lowPackage = runningPackage.copyWith(remainingSessions: 2);

/// The same package used up.
final finishedPackage = runningPackage.copyWith(id: 'old', remainingSessions: 0, status: 'Exhausted');

/// A free trial, used up.
final finishedTrial =
    runningPackage.copyWith(id: 'trial', packageName: null, totalSessions: 3, remainingSessions: 0, status: 'Exhausted', isTrial: true);

/// A package bought with money and used up; [at] is the day the desk assigned it.
SessionPackageModel boughtPackage(String id, {required DateTime at, String coach = 'Bassem'}) => finishedPackage.copyWith(
      id: id,
      trainerName: coach,
      totalPrice: const MoneyModel(amount: 1800),
      assignedAt: at,
    );

/// Feature flags the tests run with: the PT preset, optionally with one flag off.
class FakeFlags implements FeatureFlagService {
  final FeatureFlags flags;

  FakeFlags([FeatureFlags? flags]) : flags = flags ?? FeatureFlags.ptDefaults();

  FakeFlags.without(String key)
      : flags = FeatureFlags(
          values: {for (final k in FeatureFlagKeys.ptModuleDefaults) k: k != key},
          preset: 'pt_module',
          origin: FeatureFlagsOrigin.server,
        );

  @override
  FeatureFlags get current => flags;
  @override
  Stream<FeatureFlags> get changes => const Stream.empty();
  @override
  Future<FeatureFlags> load() async => flags;
  @override
  Future<FeatureFlags> refresh() async => flags;
  @override
  Future<void> clear() async {}
  @override
  void dispose() {}
}

/// Every text in [texts] is on screen exactly once.
void expectTexts(List<String> texts) {
  for (final text in texts) {
    expect(find.text(text), findsOneWidget, reason: text);
  }
}

/// None of the widgets with these keys is on screen.
void expectNoKeys(List<String> keys) {
  for (final key in keys) {
    expect(find.byKey(Key(key)), findsNothing, reason: key);
  }
}

/// Every widget with these keys is on screen.
void expectKeys(List<String> keys) {
  for (final key in keys) {
    expect(find.byKey(Key(key)), findsOneWidget, reason: key);
  }
}
