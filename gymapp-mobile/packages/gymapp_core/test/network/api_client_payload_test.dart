import 'dart:convert';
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

/// Answers every request with the same JSON body.
class _JsonAdapter implements HttpClientAdapter {
  final Object? body;

  _JsonAdapter(this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(jsonEncode(body), 200, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

/// A successful GET answered with [body], read through [parser].
Future<T> _get<T>(Object? body, T Function(dynamic data) parser) {
  final client = ApiClient(baseUrl: 'https://api.test', storage: _FakeStorage(), enableLogging: false);
  client.dio.httpClientAdapter = _JsonAdapter(body);
  return client.get<T>('/training/me/plan', parser: parser);
}

/// What a parser is handed for [body].
Future<Object?> _payload(Object? body) => _get<Object?>(body, (data) => data);

const _nothingYet = {'data': null, 'errors': null, 'meta': null};

void main() {
  // The server answers `{"data": null}` for "nothing yet" (a member with no plan, no diet, no
  // intake form). The parser used to get the whole envelope and read it as the plan, which
  // showed "load error + retry" instead of "no plan yet".
  test('a success with "data": null hands the parser null, so the plan reads "no plan yet"', () async {
    expect(await _payload(_nothingYet), isNull);

    // The member app's own plan parser.
    final plan = await _get<Map<String, dynamic>?>(
      _nothingYet,
      (data) => data is Map ? Map<String, dynamic>.from(data) : null,
    );
    expect(plan, isNull);
  });

  test('the payload is still the data field, or the body itself when there is no envelope', () async {
    expect(await _payload({'data': {'id': 'p1'}, 'errors': null}), {'id': 'p1'});
    expect(await _payload({'data': <Object?>[], 'errors': null}), isEmpty);
    expect(await _payload({'data': false}), isFalse);
    expect(await _payload({'id': 'bare'}), {'id': 'bare'});
    expect(await _payload([1, 2]), [1, 2]);
  });

  test('a parser that cannot take null fails as a clean parse error, never a raw Dart error', () async {
    await expectLater(
      _get<Map<String, dynamic>>(_nothingYet, (data) => data as Map<String, dynamic>),
      throwsA(isA<ApiException>()
          .having((e) => e.errorCode, 'errorCode', 'PARSE_ERROR')
          .having((e) => e.message, 'message', isNot(contains('subtype')))),
    );
  });
}
