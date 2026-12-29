import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// False from a request that could not reach the server until one gets an answer again. The
/// phone's own "connected" sign is not enough: a gym's Wi-Fi without internet says connected too.
final serverReachableProvider = StateProvider<bool>((ref) => true);

/// Counts the answers "you are not a member of this gym": the desk removed the member (or moved
/// them to another gym) while the app was open.
final notAMemberProvider = StateProvider<int>((ref) => 0);

/// Listens to every answer for the two things above. It stands before the other interceptors, so
/// it sees each failure as it came.
class NetWatch extends Interceptor {
  final Ref _ref;
  bool _closed = false;

  NetWatch(this._ref) {
    _ref.onDispose(() => _closed = true);
  }

  static const _noAnswer = {
    DioExceptionType.connectionError,
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
  };

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _reached(true);
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_noAnswer.contains(err.type)) _reached(false);
    if (err.response != null) _reached(true);
    if (_code(err.response?.data) == 'NOT_A_MEMBER_OF_GYM' && !_closed) {
      _ref.read(notAMemberProvider.notifier).update((n) => n + 1);
    }
    handler.next(err);
  }

  void _reached(bool reached) {
    if (!_closed) _ref.read(serverReachableProvider.notifier).state = reached;
  }

  static Object? _code(Object? body) {
    final errors = body is Map ? body['errors'] : null;
    final first = errors is List && errors.isNotEmpty ? errors.first : null;
    return first is Map ? first['code'] : null;
  }
}
