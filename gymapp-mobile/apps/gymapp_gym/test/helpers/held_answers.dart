import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../integration/helpers/test_api_client.dart';

/// Makes the fake server slow for one kind of request: the answer waits until [release],
/// so a test can do something (press Back, tap again) while it is on its way.
class HeldAnswers implements HttpClientAdapter {
  HeldAnswers(this._server, this._method);

  final HttpClientAdapter _server;
  final String _method;
  final Completer<void> _gate = Completer<void>();

  /// Lets every held answer through, and the ones after it.
  void release() => _gate.complete();

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (options.method.toUpperCase() == _method) await _gate.future;
    return _server.fetch(options, requestStream, cancelFuture);
  }

  @override
  void close({bool force = false}) => _server.close(force: force);
}

/// Holds the answers of [server] to [method] requests until the returned handle is released.
HeldAnswers holdAnswers(TestApiClient server, {String method = 'POST'}) {
  final held = HeldAnswers(server.adapter, method);
  server.apiClient.dio.httpClientAdapter = held;
  return held;
}

/// A server that is down: every request is answered with 503.
class NoAnswers implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('{"errors":[{"code":"DOWN","message":"in English"}]}', 503, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}
