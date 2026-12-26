import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What reaches the screen when an error reply was not written by the API: the proxy in front
/// of it answers with its own HTML or plain-text page while the server is down or restarting.
/// That page used to be shown as the error message.

class _FakeStorage extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'token';

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<String?> getCurrentGymId() async => 'gym-1';
}

/// Answers every request with one fixed reply.
class _FixedReply implements HttpClientAdapter {
  final int status;
  final String body;
  final String contentType;

  const _FixedReply(this.status, this.body, {this.contentType = 'text/html'});

  _FixedReply.json(this.status, Object json)
      : body = jsonEncode(json),
        contentType = Headers.jsonContentType;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString(body, status, headers: {
        Headers.contentTypeHeader: [contentType],
      });

  @override
  void close({bool force = false}) {}
}

ApiClient _clientAnswering(HttpClientAdapter reply) {
  final client = ApiClient(baseUrl: 'https://api.test', storage: _FakeStorage(), enableLogging: false);
  client.dio.httpClientAdapter = reply;
  return client;
}

/// The error a screen catches when the server side answers with [reply].
Future<ApiException> _errorFor(HttpClientAdapter reply) async {
  try {
    await _clientAnswering(reply).get<Object?>('/scheduling/sessions', parser: (data) => data);
  } on ApiException catch (e) {
    return e;
  }
  throw StateError('the request should have failed');
}

const _badGatewayPage = '<html><head><title>502 Bad Gateway</title></head><body><center>nginx</center></body></html>';

void main() {
  const proxyReplies = {
    'an HTML 502 page': _FixedReply(502, _badGatewayPage),
    'a plain-text 504': _FixedReply(504, 'Gateway Timeout', contentType: 'text/plain'),
    'a 503 with no body': _FixedReply(503, ''),
  };

  for (final MapEntry(key: what, value: reply) in proxyReplies.entries) {
    test('$what from the proxy reads as "the server has a problem", in Arabic and English', () async {
      final error = await _errorFor(reply);

      expect(error.statusCode, reply.status);
      expect(error.errorCode, ConnectionErrorText.unavailableCode);
      expect(error.message, 'The server has a problem right now. Please try again shortly.');
      expect(ConnectionErrorText.of(error, isArabic: true), 'السيرفر فيه مشكلة دلوقتي. جرّب تاني كمان شوية.');
      expect(ConnectionErrorText.of(error, isArabic: false), error.message);
      // Screens that only kept the error as text get the same wording.
      expect(ConnectionErrorText.fromText(error.toString(), isArabic: true), ConnectionErrorText.unavailable(isArabic: true));
    });
  }

  test("the API's own 500 keeps the message the API wrote", () async {
    final error = await _errorFor(_FixedReply.json(500, {
      'data': null,
      'errors': [
        {'code': 'Billing.GatewayDown', 'message': 'The payment gateway did not answer.'}
      ],
    }));

    expect(error.statusCode, 500);
    expect(error.errorCode, 'Billing.GatewayDown');
    expect(error.message, 'The payment gateway did not answer.');
    expect(ConnectionErrorText.of(error, isArabic: true), isNull);
  });

  test('a page from the proxy with another status keeps its typed error but never its text', () async {
    final error = await _errorFor(const _FixedReply(404, '404 page not found', contentType: 'text/plain'));

    expect(error, isA<NotFoundException>());
    expect(error.message, ApiException.genericMessage);
  });

  test('an unexpected error inside the app never shows its Dart text', () async {
    final client = _clientAnswering(_FixedReply.json(200, {'data': 1}));

    await expectLater(
      client.get<int>('/x', parser: (_) => throw StateError('Bad state: secret internals')),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', ApiException.genericMessage)
          .having((e) => e.errorCode, 'errorCode', 'UNKNOWN')),
    );
  });

  test("a request failure nothing mapped never shows Dio's own text", () async {
    final cancelled = CancelToken()..cancel('screen closed');

    await expectLater(
      _clientAnswering(_FixedReply.json(200, {'data': 1})).get<Object?>('/x', parser: (d) => d, cancelToken: cancelled),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', ConnectionErrorText.offline(isArabic: false))
          .having((e) => e.errorCode, 'errorCode', ConnectionErrorText.networkCode)),
    );
  });
}
