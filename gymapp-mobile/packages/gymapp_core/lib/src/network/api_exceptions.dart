import '../errors/failure.dart';

/// Custom exceptions for API error handling.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? errorCode;
  final List<String> errors;

  /// The message of a failure that has nothing better to say: an error reply that is not the
  /// API's JSON envelope, or an unexpected error inside the app. Screens do not show it as it
  /// is: `AppErrorWidget` and the apps' error-text helpers swap it for a localised line.
  static const String genericMessage = 'Something went wrong.';

  const ApiException({
    required this.message,
    this.statusCode,
    this.errorCode,
    this.errors = const [],
  });

  @override
  String toString() => 'ApiException($statusCode): $message';

  Failure toFailure() {
    if (statusCode == null) {
      return const NetworkFailure();
    }
    return ServerFailure.fromStatusCode(
      statusCode!,
      message: message,
    );
  }
}

class UnauthorizedException extends ApiException {
  const UnauthorizedException({
    String message = 'Authentication required',
  }) : super(message: message, statusCode: 401, errorCode: 'UNAUTHORIZED');
}

/// A 403 for this caller. [code] keeps the server's error code (e.g. `Training.StarterPlan.Forbidden`)
/// so a screen can explain the reason; without one it is `FORBIDDEN`.
class ForbiddenException extends ApiException {
  const ForbiddenException({
    String message = 'Access denied',
    String? code,
  }) : super(message: message, statusCode: 403, errorCode: code ?? 'FORBIDDEN');
}

/// `403 FEATURE_DISABLED:<key>` — the feature is OFF for this gym. Screens should
/// treat it as "not available" (the flags refresh hides the feature), never show it raw.
class FeatureDisabledException extends ApiException {
  final String featureKey;

  const FeatureDisabledException({required this.featureKey})
      : super(
          message: 'This feature is not available for your gym.',
          statusCode: 403,
          errorCode: 'FEATURE_DISABLED',
        );
}

class NotFoundException extends ApiException {
  const NotFoundException({
    String message = 'Resource not found',
  }) : super(message: message, statusCode: 404, errorCode: 'NOT_FOUND');
}

/// A 400: something in the request was refused. [code] keeps the server's reason (e.g.
/// `Scheduling.NoSessionsRemaining`) so a screen can say it; without one it is `VALIDATION_ERROR`.
class ValidationException extends ApiException {
  final Map<String, String> fieldErrors;

  const ValidationException({
    String message = 'Validation error',
    this.fieldErrors = const {},
    List<String> errors = const [],
    String? code,
  }) : super(
          message: message,
          statusCode: 400,
          errorCode: code ?? 'VALIDATION_ERROR',
          errors: errors,
        );
}

class FeatureGatedException extends ApiException {
  final String featureCode;
  final String requiredPlan;

  const FeatureGatedException({
    required this.featureCode,
    required this.requiredPlan,
  }) : super(
          message: 'Feature requires $requiredPlan plan',
          statusCode: 403,
          errorCode: 'FEATURE_GATED',
        );

  @override
  Failure toFailure() => FeatureGatedFailure(
        featureCode: featureCode,
        requiredPlan: requiredPlan,
      );
}

class StorageLimitException extends ApiException {
  final int currentCount;
  final int maxCount;
  final String resourceType;

  const StorageLimitException({
    required this.currentCount,
    required this.maxCount,
    required this.resourceType,
  }) : super(
          message: 'Storage limit reached',
          statusCode: 403,
          errorCode: 'STORAGE_LIMIT',
        );

  @override
  Failure toFailure() => StorageLimitFailure(
        currentCount: currentCount,
        maxCount: maxCount,
        resourceType: resourceType,
      );
}

class GymSuspendedException extends ApiException {
  const GymSuspendedException()
      : super(
          message: 'Gym subscription is suspended',
          statusCode: 403,
          errorCode: 'GYM_SUSPENDED',
        );

  /// What members and coaches read when [error] is their gym being suspended; null otherwise.
  static String? textOf(Object error, {required bool isArabic}) {
    if (error is! GymSuspendedException) return null;
    return isArabic
        ? 'اشتراك الجيم موقوف دلوقتي. كلّم إدارة الجيم.'
        : "The gym's account is suspended. Please contact your gym.";
  }

  @override
  Failure toFailure() => const GymSuspendedFailure();
}
