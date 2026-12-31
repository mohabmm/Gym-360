import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_core/src/net/internet_probe.dart';

/// A real little server on this machine that answers every address with [status].
Future<String> _serving(int status, {String body = ''}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) {
    request.response
      ..statusCode = request.uri.path == '/health/live' || request.uri.path == '/generate_204' ? status : 500
      ..write(body)
      ..close();
  });
  return 'http://127.0.0.1:${server.port}';
}

/// Takes the call and never answers.
Future<String> _silent() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(server.close);
  server.listen((_) {});
  return 'http://127.0.0.1:${server.port}';
}

const _nowhere = 'http://127.0.0.1:1';

class _Phone implements Connectivity {
  @override
  Future<ConnectivityResult> checkConnectivity() async => ConnectivityResult.none;
  @override
  Stream<ConnectivityResult> get onConnectivityChanged => const Stream.empty();
}

void main() {
  Future<bool> answers(String server) {
    final world = PhoneNetWorld(apiBaseUrl: server);
    addTearDown(world.close);
    return world.serverAnswers();
  }

  test('the server answers only when its own health page says so', () async {
    expect(await answers(await _serving(200, body: 'Healthy')), isTrue);
    expect(await answers('${await _serving(200)}/api/v1'), isTrue, reason: 'the page is not under the address of the API');
    expect(await answers(await _serving(404, body: '404 page not found')), isFalse, reason: 'the proxy of a stopped server');
    expect(await answers(await _serving(503)), isFalse);
    expect(await answers(_nowhere), isFalse);
  });

  Future<bool> internet(List<String> sites) =>
      internetIsThere(pages: [for (final site in sites) '$site/generate_204'], patience: const Duration(milliseconds: 400));

  test('the internet is there when one of the two pages answers', () async {
    expect(await internet([_nowhere, await _serving(204)]), isTrue);
    expect(await internet([_nowhere, _nowhere]), isFalse);
  });

  test('a page that does not come in time is no internet', () async {
    expect(await internet([await _silent()]), isFalse);
  });

  // The hotel or café kind of Wi-Fi, and a line whose data ran out.
  test('a sign-in page in place of the answer is no internet', () async {
    expect(await internet([await _serving(200, body: '<html>Sign in to the Wi-Fi</html>'), await _serving(302)]), isFalse);
  });

  test('it hears from the phone whether there is a network', () async {
    final world = PhoneNetWorld(apiBaseUrl: _nowhere, phone: ConnectivityService(connectivity: _Phone()));
    await world.open();
    expect(world.hasNetwork, isFalse);
    world.close();
  });
}
