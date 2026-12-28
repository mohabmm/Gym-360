import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/my_progress_widgets.dart';

/// Twelve sessions with [left] to go, bought in month [bought] of the year.
SessionPackageModel _package(String id, {required int bought, int left = 2}) => SessionPackageModel(
      id: id,
      status: 'Active',
      trainerId: 'coach-of-$id',
      totalSessions: 12,
      remainingSessions: left,
      startDate: DateTime(2026, bought),
    );

/// The package the "I want to renew" card on My progress is about.
Future<String?> _renews(List<SessionPackageModel> packages) async {
  final phone = ProviderContainer(overrides: [activePackagesProvider.overrideWith((ref) async => packages)]);
  addTearDown(phone.dispose);
  final low = phone.listen(lowPackageProvider, (_, __) {});
  await pumpEventQueue();
  return low.read()?.id;
}

void main() {
  test('with two nearly used, renewing is about the newer one: the coach they train with now', () async {
    expect(await _renews([_package('old', bought: 9), _package('new', bought: 12)]), 'new');
    expect(await _renews([_package('new', bought: 12), _package('old', bought: 9)]), 'new');
  });

  test('a member with a fresh package beside the used one is not asked to renew', () async {
    expect(await _renews([_package('old', bought: 9), _package('new', bought: 12, left: 12)]), isNull);
  });

  // Home said "running low" at 3 left and this screen at 2; and a new package of 2 was asked to renew at once.
  test('it starts at the same number as on Home and at the desk, once something was used', () async {
    expect(await _renews([_package('p', bought: 12, left: 4)]), isNull);
    expect(await _renews([_package('p', bought: 12, left: SessionPackageBalance.lowAt)]), 'p');
    expect(await _renews([_package('new', bought: 12).copyWith(totalSessions: 2)]), isNull);
  });

  test('a free trial is never renewed', () async {
    expect(await _renews([_package('trial', bought: 12).copyWith(isTrial: true)]), isNull);
  });
}
