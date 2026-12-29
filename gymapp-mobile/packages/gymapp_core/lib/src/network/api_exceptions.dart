/// Custom exceptions for API error handling.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? errorCode;
  final List<String> errors;

  /// What the server sent with a refusal for the app to ask about (a 409): e.g. which session is in the way.
  final Map<String, dynamic>? details;

  /// The message of a failure that has nothing better to say: an error reply that is not the
  /// API's JSON envelope, or an unexpected error inside the app. Screens do not show it as it
  /// is: `AppErrorWidget` and the apps' error-text helpers swap it for a localised line.
  static const String genericMessage = 'Something went wrong.';

  /// The server's code for a wrong email or password, and for a wrong current password.
  static const String wrongPasswordCode = 'User.InvalidCredentials';

  /// The new password is the one they have now, or the shared first one.
  static const String samePasswordCode = 'User.PasswordNotChanged';
  static const String sharedPasswordCode = 'User.PasswordIsTheSharedOne';

  const ApiException({
    required this.message,
    this.statusCode,
    this.errorCode,
    this.errors = const [],
    this.details,
  });

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// A 401. [code] keeps the server's reason, as in [ForbiddenException].
class UnauthorizedException extends ApiException {
  /// [code] keeps the server's reason, e.g. `User.InvalidCredentials` for a wrong password.
  const UnauthorizedException({
    String message = 'Authentication required',
    String? code,
  }) : super(message: message, statusCode: 401, errorCode: code ?? 'UNAUTHORIZED');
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

/// A 404. [code] says what is gone (e.g. `Billing.PackageNotFound`), as in [ForbiddenException].
class NotFoundException extends ApiException {
  const NotFoundException({
    String message = 'Resource not found',
    String? code,
  }) : super(message: message, statusCode: 404, errorCode: code ?? 'NOT_FOUND');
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
        ? 'التطبيق مش شغال في الجيم بتاعك دلوقتي. كلّم إدارة الجيم.'
        : "The app is not running at your gym right now. Please ask the gym.";
  }
}
