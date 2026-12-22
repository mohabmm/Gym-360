import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';

import 'integration/helpers/fake_secure_storage.dart';
import 'integration/helpers/sample_payloads.dart';

void main() {
  final member = UserModel.fromJson(Samples.user());

  test('a saved gym is used as it is', () async {
    final storage = FakeSecureStorage({SecureStorageKey.currentGymId: 'saved-gym'});

    expect(await memberGymId(member, storage), 'saved-gym');
  });

  test('a gym that can no longer be read is taken from the profile and saved again', () async {
    final storage = FakeSecureStorage();

    expect(await memberGymId(member, storage), 'gym-1');
    expect(await storage.getCurrentGymId(), 'gym-1');
  });

  test('a member with no gym yet has none', () async {
    final unlinked = UserModel.fromJson({...Samples.user(), 'gymId': null});

    expect(await memberGymId(unlinked, FakeSecureStorage()), isNull);
  });
}
