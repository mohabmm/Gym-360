import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../support/fake_hub_server.dart';

void main() {
  // The apps build the branding hub with nothing but the token the session started with.
  test("the branding hub as the apps build it reads the token from the app's own storage", () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // the binding refuses real connections; this one stays on this computer
    FlutterSecureStorage.setMockInitialValues({StorageKeys.accessToken: 'token-after-refresh'});
    final server = await FakeHubServer.start();
    addTearDown(server.stop);
    final hub = BrandingHubService(accessToken: 'token-at-start', baseUrl: server.url);
    addTearDown(hub.disconnect);

    await hub.connect();

    expect(server.connections.single.$2, 'Bearer token-after-refresh');
  });
}
