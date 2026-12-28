import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';

import '../../phone/phone_harness.dart';

SessionPackageModel _package(String coach, String status) =>
    SessionPackageModel(id: coach, trainerId: coach, trainerName: coach, status: status, totalSessions: 2);

Future<String?> _coachOf(List<SessionPackageModel> packages) async {
  final app = ProviderContainer(overrides: [
    authProvider.overrideWith(SignedInMember.new),
    activePackagesProvider.overrideWith((ref) async => packages.where((p) => p.status == 'Active').toList()),
    allPackagesProvider.overrideWith((ref) async => packages),
  ]);
  addTearDown(app.dispose);
  app.listen(myCoachNameProvider, (_, __) {});
  await app.read(activePackagesProvider.future);
  await app.read(allPackagesProvider.future);
  return app.read(myCoachNameProvider);
}

void main() {
  test('the coach keeps their name once the trial or the package is over', () async {
    expect(await _coachOf([_package('Karim', 'Exhausted')]), 'Karim');
  });

  test('the coach of the running package comes before the one of an older package', () async {
    expect(await _coachOf([_package('Dina', 'Exhausted'), _package('Karim', 'Active')]), 'Karim');
  });
}
