import 'package:dio/dio.dart';

import 'net_monitor.dart';
import 'net_status.dart';

/// Tells [NetMonitor] of every answer and every request that got none, and writes on the failed
/// request what was found to be in the way. It stands before the other interceptors, so it sees each
/// failure as it came.
class NetWatch extends Interceptor {
  final NetMonitor _monitor;

  NetWatch(this._monitor);

  static const _foundKey = 'net_found';

  /// What was in the way of a failed request, once [NetWatch] has seen it.
  static NetStatus? foundOn(RequestOptions request) => request.extra[_foundKey] as NetStatus?;

  /// [to] failed because of [from], which it had to send first.
  static void passOn(RequestOptions from, RequestOptions to) => to.extra[_foundKey] = foundOn(from);

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _monitor.requestAnswered();
    handler.next(response);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.type == DioExceptionType.cancel) return handler.next(err);
    if (_isFromTheServer(err.response)) {
      _monitor.requestAnswered();
    } else {
      err.requestOptions.extra[_foundKey] = await _monitor.requestFailed();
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
