import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SecureStorageService storage;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    storage = SecureStorageService();
    await storage.saveTokens(accessToken: const AccessToken('access'), refreshToken: const RefreshToken('refresh'));
    await storage.saveCurrentGymId(const GymId('g1'));
    await storage.saveFcmToken('phone');
  });

  Future<List<String?>> kept() async => [
        await storage.getAccessToken(),
        await storage.getRefreshToken(),
        await storage.getCurrentGymId(),
        await storage.getFcmToken(),
      ];

  test('the login, the gym and the phone\'s token are there at the next start', () async {
    expect(await kept(), ['access', 'refresh', 'g1', 'phone']);
  });

  test('an ended session forgets the login only', () async {
    await storage.clearTokens();

    expect(await kept(), [null, null, 'g1', 'phone']);
  });

  test('signing out leaves nothing of the person on the phone', () async {
    await storage.clearAll();

    expect(await kept(), [null, null, null, null]);
    expect(await storage.hasUnreadableLogin(), isFalse);
  });
}
