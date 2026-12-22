import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/data/datasources/membership_remote_datasource.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';

import '../home/journey_fixtures.dart';

/// Counts the requests and answers with one running package.
class _CountingSource implements MembershipRemoteDataSource {
  int requests = 0;

  @override
  Future<List<SessionPackageModel>> getActivePackages({String? status}) async {
    requests++;
    return [runningPackage];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The gym the member is signed in to, changed by the test as sign-in finishes.
final _gym = StateProvider<String?>((ref) => null);

void main() {
  late _CountingSource source;
  late ProviderContainer container;

  setUp(() {
    source = _CountingSource();
    container = ProviderContainer(overrides: [
      membershipRemoteDataSourceProvider.overrideWithValue(source),
      memberGymIdProvider.overrideWith((ref) => ref.watch(_gym)),
    ]);
    addTearDown(container.dispose);
  });

  test('nothing is asked before the gym is known', () async {
    await expectLater(container.read(allPackagesProvider.future), throwsA(isA<ApiException>()));

    expect(source.requests, 0);
  });

  test('the packages load once the gym is known, without a retry by hand', () async {
    container.listen(allPackagesProvider, (_, __) {});
    await pumpEventQueue();

    container.read(_gym.notifier).state = 'gym-1';

    expect(await container.read(allPackagesProvider.future), [runningPackage]);
    expect(source.requests, 1);
  });
}
