import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Counts the answers "you are not a member of this gym": the desk removed the member (or moved
/// them to another gym) while the app was open.
final notAMemberProvider = StateProvider<int>((ref) => 0);

/// Listens to every refusal for the one above. It stands before the other interceptors, so it sees
/// each failure as it came.
class MembershipWatch extends Interceptor {
  final Ref _ref;
  bool _closed = false;

  MembershipWatch(this._ref) {
    _ref.onDispose(() => _closed = true);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (_code(err.response?.data) == 'NOT_A_MEMBER_OF_GYM' && !_closed) {
      _ref.read(notAMemberProvider.notifier).update((n) => n + 1);
    }
    handler.next(err);
  }

  static Object? _code(Object? body) {
    final errors = body is Map ? body['errors'] : null;
    final first = errors is List && errors.isNotEmpty ? errors.first : null;
    return first is Map ? first['code'] : null;
  }
}
