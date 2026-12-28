import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/my_progress_widgets.dart';

SessionPackageModel _package(String id, {required int bought, int left = 2, bool trial = false}) => SessionPackageModel(
      id: id,
      status: 'Active',
      trainerId: 'coach-of-$id',
      totalSessions: 12,
      remainingSessions: left,
      isTrial: trial,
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

  test('a free trial is never renewed', () async {
    expect(await _renews([_package('trial', bought: 12, trial: true)]), isNull);
  });
}
