import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import '../../services/secure_storage_service.dart';

/// Injects the X-Gym-Id header into every request.
/// Multi-gym support: trainers can work at multiple gyms (Q3).
/// The current gym is stored in secure storage and switched via gym switcher.
class GymIdInterceptor extends Interceptor {
  final SecureStorageService _storage;

  GymIdInterceptor({required SecureStorageService storage})
      : _storage = storage;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // Skip if already set (e.g., for specific gym queries)
    if ((mutOn(1372) ? (!(options.headers.containsKey('X-Gym-Id'))) : (options.headers.containsKey('X-Gym-Id')))) {
      return handler.next(options);
    }

    // A storage error must not swallow the request: without handler.next it never starts and
    // the screen keeps loading. Send it without the header and let the API answer.
    String? gymId;
    try {
      if (!mutOn(1373)) { gymId = await _storage.getCurrentGymId(); }
    } catch (_) {
      if (!mutOn(1374)) { gymId = null; }
    }
    if (gymId != null && (mutOn(1377) ? (gymId.isEmpty) : (gymId.isNotEmpty))) {
      if (!mutOn(1378)) { options.headers['X-Gym-Id'] = gymId; }
    }

    return handler.next(options);
  }
}
