import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// One white dot.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==');

/// The gym's server: gives a photo only to somebody signed in.
class _Server implements HttpClientAdapter {
  final asked = <String>[];
  bool down = false;

  /// Answers wait for this, when it is set.
  Completer<void>? slow;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    asked.add(options.path);
    await slow?.future;
    if (down) throw DioException.connectionError(requestOptions: options, reason: 'no network');
    final signedIn = options.headers['Authorization'] == 'Bearer login';
    return ResponseBody.fromBytes(signedIn ? _png : const [], signedIn ? 200 : 403);
  }

  @override
  void close({bool force = false}) {}
}

class _Storage extends SecureStorageService {
  @override
  Future<String?> read(SecureStorageKey key) async => key == SecureStorageKey.accessToken ? 'login' : null;
}

void main() {
  late _Server server;
  late ApiClient client;

  setUp(() {
    AuthImage.clearCache();
    server = _Server();
    client = ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false)..dio.httpClientAdapter = server;
  });

  Future<void> show(WidgetTester tester, String url) async {
    await tester.pumpWidget(MaterialApp(home: AuthImage(client: client, url: url)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  final photo = find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage);
  final broken = find.byIcon(Icons.broken_image_outlined);

  testWidgets('a photo is asked for with the login, once, until the next person signs in', (tester) async {
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(photo, findsOneWidget);
    expect(server.asked, ['/api/v1/progress/photos/1/file']);

    await tester.pumpWidget(const SizedBox());
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(photo, findsOneWidget);
    expect(server.asked, hasLength(1));

    AuthImage.clearCache();
    await tester.pumpWidget(const SizedBox());
    await show(tester, '/api/v1/progress/photos/1/file');
    expect(server.asked, ['/api/v1/progress/photos/1/file', '/api/v1/progress/photos/1/file']);
  });

  // It stayed a broken picture until the member left the screen and came back.
  testWidgets('a photo that did not load for lack of network loads when the screen is refreshed', (tester) async {
    server.down = true;
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(broken, findsOneWidget);

    server.down = false;
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(broken, findsNothing);
    expect(photo, findsOneWidget);
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(server.asked, hasLength(2), reason: 'a photo already shown is not asked for again');
  });

  // Before and after side by side showed the same picture: the first one was kept as the second.
  testWidgets('swapping to another photo while the first is on its way never mixes the two', (tester) async {
    final network = server.slow = Completer<void>();
    await show(tester, 'api/v1/progress/photos/1/file');
    await show(tester, 'api/v1/progress/photos/2/file');
    network.complete();
    await show(tester, 'api/v1/progress/photos/2/file');

    server.asked.clear();
    await show(tester, 'api/v1/progress/photos/1/file');
    expect(server.asked, isEmpty, reason: 'the first photo was kept as the first photo');
  });

  testWidgets('another photo in the same place is that photo; an address that is no link is a broken picture', (tester) async {
    await show(tester, 'api/v1/progress/photos/1/file');
    await show(tester, 'api/v1/progress/photos/2/file');
    expect(server.asked, ['/api/v1/progress/photos/1/file', '/api/v1/progress/photos/2/file']);

    await show(tester, 'C:/photos/2.jpg');
    expect(broken, findsOneWidget);
    expect(server.asked, hasLength(2));
  });
}
