import 'dart:async';

import 'package:dio/dio.dart';

import 'net_monitor.dart';
import 'net_status.dart';

/// Tells [NetMonitor] of every answer and every request that got none, and writes on the failed
/// request what was found to be in the way. It stands before the other interceptors, so it sees each
/// failure as it came.
///
/// Nobody waits for a request that has no way through: with no internet it is not sent, and one that
/// hangs (a gym's Wi-Fi whose line is down takes it and never answers) ends once that is known.
class NetWatch extends Interceptor {
  final NetMonitor _monitor;

  /// How long a request goes without an answer before the net itself is asked about.
  final Duration patience;

  NetWatch(this._monitor, {this.patience = const Duration(seconds: 3)});

  static const _foundKey = 'net_found';

  /// What was in the way of a failed request, once [NetWatch] has seen it.
  static NetStatus? foundOn(RequestOptions request) => request.extra[_foundKey] as NetStatus?;

  /// [to] failed because of [from], which it had to send first.
  static void passOn(RequestOptions from, RequestOptions to) => to.extra[_foundKey] = foundOn(from);

  static const _waitKey = 'net_wait';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_monitor.status.isNoInternet) {
      return handler.reject(DioException.connectionError(requestOptions: options, reason: 'no internet'), true);
    }
    // A photo or a voice note fills a weak line by itself, and the question about the net would get lost.
    if (options.data is! FormData) options.extra[_waitKey] = _Wait(options, patience, _monitor.requestFailed);
    handler.next(options);
  }

  static _Wait? _endWait(RequestOptions options) => (options.extra.remove(_waitKey) as _Wait?)?..end();

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _endWait(response.requestOptions);
    _monitor.requestAnswered();
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    if (_endWait(request)?.gaveUp ?? false) {
      request
        ..cancelToken = null
        ..extra[_foundKey] = _monitor.status;
      // It may have arrived: whoever asks "did the server do it anyway?" goes by this type.
      return handler.next(DioException.receiveTimeout(timeout: patience, requestOptions: request));
    }
    if (err.type == DioExceptionType.cancel) return handler.next(err);
    if (_isFromTheServer(err.response)) {
      _monitor.requestAnswered();
    } else {
      request.extra[_foundKey] = await _monitor.requestFailed();
    }
    handler.next(err);
  }

  /// The API refuses with its JSON object, or with a bare status ("401"). A page in its place, for
  /// "not found" or "bad gateway", is the proxy's: the server behind it is stopped.
  static bool _isFromTheServer(Response<dynamic>? response) {
    if (response == null) return false;
    final status = response.statusCode ?? 500;
    return response.data is Map || (status < 500 && status != 404);
  }
}

/// A request on its way. Without an answer for a while, the net is asked about, and the request is
/// given up when there is none.
class _Wait {
  final RequestOptions _request;
  final Future<NetStatus> Function() _askAboutNet;
  late final Timer _timer;
  bool _isOver = false;
  bool gaveUp = false;

  _Wait(this._request, Duration patience, this._askAboutNet) {
    _request.cancelToken ??= CancelToken()..requestOptions = _request;
    _timer = Timer(patience, _asks);
  }

  Future<void> _asks() async {
    final found = await _askAboutNet();
    if (_isOver || !found.isNoInternet) return;
    gaveUp = true;
    _request.cancelToken?.cancel();
  }

  void end() {
    _isOver = true;
    _timer.cancel();
  }
}
