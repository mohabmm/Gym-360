import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// In-memory stand-in so the client never touches the platform keychain.
class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'token';

  @override
  Future<String?> getCurrentGymId() async => 'gym-1';
}

/// Answers every request with the same audio bytes, the way the voice report endpoint does.
class _AudioAdapter implements HttpClientAdapter {
  final Uint8List body;

  _AudioAdapter(this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromBytes(body, 200, headers: {
        Headers.contentTypeHeader: ['audio/mp4'],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  test('getBytes returns a recording through every interceptor', () async {
    // The start of an .m4a file: a box size and "ftyp".
    final audio = Uint8List.fromList([0, 0, 0, 24, 102, 116, 121, 112, 77, 52, 65, 32]);
    final client = ApiClient(baseUrl: 'https://api.test', storage: _FakeStorage(), enableLogging: false);
    client.dio.httpClientAdapter = _AudioAdapter(audio);

    final bytes = await client.getBytes('/scheduling/sessions/s1/voice-note/audio');

    expect(bytes, audio);
  });
}
