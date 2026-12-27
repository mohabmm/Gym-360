import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:signalr_netcore/signalr_client.dart';

/// The live connections (chat, branding) were built with the access token as it was when the
/// session started. The token is renewed every hour, so every reconnect after that was refused
/// until the app was restarted.

class _FakeStorage extends SecureStorageService {
  String? accessToken = 'token-at-start';
  bool failReads = false;

  @override
  Future<String?> getAccessToken() async {
    if (failReads) throw StateError('stored token cannot be decrypted');
    return accessToken;
  }
}

void main() {
  final hubs = <String, HttpConnectionOptions Function(_FakeStorage storage)>{
    'chat': (storage) => ChatService(
          ApiClient(baseUrl: 'https://api.test', storage: storage, enableLogging: false),
          accessToken: 'token-at-start',
        ).connectionOptions,
    'branding': (storage) =>
        BrandingHubService(accessToken: 'token-at-start', readAccessToken: storage.getAccessToken).connectionOptions,
  };

  for (final MapEntry(key: hub, value: optionsFor) in hubs.entries) {
    test('the $hub hub connects with the token stored at that moment, not the one it started with', () async {
      final storage = _FakeStorage();
      final tokenForConnect = optionsFor(storage).accessTokenFactory!;

      expect(await tokenForConnect(), 'token-at-start');

      storage.accessToken = 'token-after-refresh';
      expect(await tokenForConnect(), 'token-after-refresh', reason: 'a reconnect after the hourly refresh');

      storage.failReads = true;
      expect(await tokenForConnect(), 'token-at-start', reason: 'an unreadable store falls back, it does not throw');
    });
  }

  // The apps build the branding hub with nothing but the token the session started with.
  test("the branding hub as the apps build it reads the token from the app's own storage", () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({StorageKeys.accessToken: 'token-after-refresh'});

    final options = BrandingHubService(accessToken: 'token-at-start').connectionOptions;

    expect(await options.accessTokenFactory!(), 'token-after-refresh');
  });
}
