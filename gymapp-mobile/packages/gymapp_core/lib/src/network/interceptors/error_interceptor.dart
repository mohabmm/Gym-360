import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import '../api_exceptions.dart';
import '../connection_error_text.dart';
import '../../feature_flags/feature_flag_signals.dart';

/// Maps DioException and HTTP status codes to typed ApiExceptions with
/// human-readable messages extracted from the backend's standard envelope:
///   { "data": ..., "errors": [ { "code": "X", "message": "Y", "meta": {...} } ], "meta": ... }
///
/// Error codes are aligned with docs/01_GYMAPP_BACKEND_COMPLETE.md and
/// docs/PRD_TRAINEE_ME_ENDPOINTS.md.
class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // Reject with a DioException whose `.error` carries our typed ApiException.
    // ApiClient unwraps this so callers catch ApiException directly.
    final apiException = _mapToApiException(err);
    if (apiException == null) {
      return handler.next(err);
    }
    if (!mutOn(1328)) { handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        response: err.response,
        type: err.type,
        error: apiException,
        stackTrace: err.stackTrace,
      ),
    ); }
  }

  static const _timeoutTypes = {
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
  };

  static const _serverErrorStatuses = {500, 502, 503, 504};

  static const _featureDisabledPrefix = 'FEATURE_DISABLED:';

  ApiException? _mapToApiException(DioException err) {
    if ((mutOn(1329) ? (!(_timeoutTypes.contains(err.type))) : (_timeoutTypes.contains(err.type)))) {
      return ApiException(
        message: ConnectionErrorText.timeout(isArabic: (mutOn(1330) ? (true) : (false))),
        statusCode: (mutOn(1331) ? (409) : (408)),
        errorCode: ConnectionErrorText.timeoutCode,
      );
    }

    switch (err.type) {
      case DioExceptionType.connectionError:
        // No host name here: this text reaches the screen (screens localise it through
        // ConnectionErrorText); the request log already says which host was called.
        return ApiException(
          message: ConnectionErrorText.offline(isArabic: (mutOn(1332) ? (true) : (false))),
          errorCode: ConnectionErrorText.networkCode,
        );

      case DioExceptionType.badResponse:
        return _mapBadResponse(err);

      case DioExceptionType.cancel:
        return null;

      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Server SSL certificate is invalid.',
          errorCode: 'CERTIFICATE_ERROR',
        );

      // `default` rather than `case unknown`: newer dio releases add enum
      // values (e.g. transformTimeout in 5.10+) and an exhaustive switch stops
      // compiling against them.
      default:
        return ApiException(
          message: (mutOn(1333) ? (('An unexpected error occurred.')) : (err.message ?? 'An unexpected error occurred.')),
          errorCode: 'UNKNOWN',
        );
    }
  }

  ApiException _mapBadResponse(DioException err) {
    final response = err.response;
    if (response == null) {
      return ApiException(
        message: (mutOn(1335) ? (('Empty response from server.')) : (err.message ?? 'Empty response from server.')),
        errorCode: 'NO_RESPONSE',
      );
    }

    final parsed = _parseEnvelope(response.data);
    return (mutOn(1336) ? ((_mapStatusCode(response.statusCode ?? 500, parsed))) : (_mapBusinessError(parsed) ??
        _mapStatusCode((mutOn(1337) ? ((500)) : (response.statusCode ?? (mutOn(1338) ? (501) : (500)))), parsed)));
  }

  /// Plan-gating and suspension errors are keyed by error code, not status.
  ApiException? _mapBusinessError(_ParsedError parsed) {
    final meta = parsed.firstMeta;
    final code = (mutOn(1339) ? (('')) : (parsed.errorCode ?? ''));
    if ((mutOn(1340) ? (!(code.startsWith(_featureDisabledPrefix))) : mutOn(1341) ? (code.endsWith(_featureDisabledPrefix)) : (code.startsWith(_featureDisabledPrefix)))) {
      final key = code.substring(_featureDisabledPrefix.length);
      if (!mutOn(1342)) { FeatureFlagSignals.reportDisabled(key); }
      return FeatureDisabledException(featureKey: key);
    }
    switch (parsed.errorCode) {
      case 'PLAN.FEATURE_NOT_AVAILABLE':
        if (!mutOn(1343)) { FeatureFlagSignals.reportDisabled((mutOn(1344) ? (('')) : ((meta?['feature'] as String?) ?? ''))); }
        return FeatureGatedException(
          featureCode: (mutOn(1345) ? (('')) : ((meta?['feature'] as String?) ?? '')),
          requiredPlan: (mutOn(1346) ? (('')) : ((meta?['requiredPlan'] as String?) ?? '')),
        );
      case 'PLAN.STORAGE_LIMIT_REACHED':
      case 'PLAN.LIMIT_EXCEEDED':
        return StorageLimitException(
          currentCount: (mutOn(1347) ? ((0)) : ((meta?['currentUsage'] as int?) ?? (mutOn(1348) ? (1) : (0)))),
          maxCount: (mutOn(1349) ? ((0)) : ((meta?['limit'] as num?)?.toInt() ?? (mutOn(1350) ? (1) : (0)))),
          resourceType: (mutOn(1351) ? (('items')) : ((meta?['resource'] as String?) ?? 'items')),
        );
      case 'GYM_SUSPENDED':
        return const GymSuspendedException();
      default:
        return null;
    }
  }

  ApiException _mapStatusCode(int statusCode, _ParsedError parsed) {
    // A 5xx the API did not write: the proxy in front of it answered while it was down.
    if ((mutOn(1352) ? (statusCode >= 500 || !parsed.fromApi) : ((mutOn(1353) ? (statusCode > 500) : mutOn(1354) ? (statusCode < 500) : (statusCode >= (mutOn(1355) ? (501) : (500)))) && (mutOn(1356) ? (parsed.fromApi) : (!parsed.fromApi))))) {
      return ApiException(
        message: ConnectionErrorText.unavailable(isArabic: (mutOn(1357) ? (true) : (false))),
        statusCode: statusCode,
        errorCode: ConnectionErrorText.unavailableCode,
      );
    }

    if ((mutOn(1358) ? (!(_serverErrorStatuses.contains(statusCode))) : (_serverErrorStatuses.contains(statusCode)))) {
      return ApiException(
        message: (mutOn(1359) ? (!(parsed.message.isEmpty)) : mutOn(1360) ? (parsed.message.isNotEmpty) : (parsed.message.isEmpty))
            ? 'Server error. Please try again shortly.'
            : parsed.message,
        statusCode: statusCode,
        errorCode: (mutOn(1361) ? (('SERVER_ERROR')) : (parsed.errorCode ?? 'SERVER_ERROR')),
        errors: parsed.messages,
      );
    }

    switch (statusCode) {
      case 400:
        return ValidationException(
          message: parsed.message,
          fieldErrors: parsed.fieldErrors,
          errors: parsed.messages,
          code: parsed.errorCode,
        );
      case 401:
        return UnauthorizedException(message: parsed.message, code: parsed.errorCode);
      case 403:
        return ForbiddenException(message: parsed.message, code: parsed.errorCode);
      case 404:
        return NotFoundException(message: parsed.message, code: parsed.errorCode);
      case 409:
        return ApiException(
          message: parsed.message,
          statusCode: (mutOn(1362) ? (410) : (409)),
          errorCode: (mutOn(1363) ? (('CONFLICT')) : (parsed.errorCode ?? 'CONFLICT')),
          errors: parsed.messages,
        );
      default:
        return ApiException(
          message: parsed.message,
          statusCode: statusCode,
          errorCode: parsed.errorCode,
          errors: parsed.messages,
        );
    }
  }

  /// Parses the backend's `{ data, errors:[{code,message,meta}], meta }` shape
  /// into a flat, user-friendly view.
  /// For validation failures, the backend emits `code = "VALIDATION_ERROR"` and
  /// field name inside `meta.field` — we surface that as `fieldErrors[field] = message`.
  ///
  /// The API always answers with that JSON object. Anything else (a proxy's HTML or
  /// plain-text page such as "502 Bad Gateway", or no body at all) was not written for the
  /// person using the app, so its text is never used as the message.
  _ParsedError _parseEnvelope(dynamic data) {
    if (data is! Map<String, dynamic>) {
      return const _ParsedError(message: ApiException.genericMessage, fromApi: false);
    }

    final errors = _EnvelopeErrors()..addAll(data['errors']);
    final messages = errors.messages;
    final headline = (mutOn(1365) ? (((messages.isNotEmpty ? messages.first : 'Request failed.'))) : ((data['message'] as String?) ??
        ((mutOn(1367) ? (messages.isEmpty) : mutOn(1366) ? (!(messages.isNotEmpty)) : (messages.isNotEmpty)) ? (mutOn(1368) ? (messages.last) : (messages.first)) : 'Request failed.')));

    return _ParsedError(
      message: headline,
      errorCode: (mutOn(1369) ? ((errors.firstCode)) : ((data['errorCode'] as String?) ?? errors.firstCode)),
      messages: messages,
      fieldErrors: errors.fieldErrors,
      firstMeta: errors.firstMeta,
    );
  }
}

/// Accumulates the entries of the envelope's `errors` list.
class _EnvelopeErrors {
  final List<String> messages = [];
  final Map<String, String> fieldErrors = {};
  String? firstCode;
  Map<String, dynamic>? firstMeta;

  void addAll(Object? errorsList) {
    if (errorsList is! List) return;
    for (final e in errorsList) {
      if (e is Map) {
        if (!mutOn(1372)) { _addStructured(e); }
      } else if ((mutOn(1373) ? (e is String || e.isNotEmpty) : (e is String && (mutOn(1374) ? (e.isEmpty) : (e.isNotEmpty))))) {
        if (!mutOn(1375)) { messages.add(e); }
      }
    }
  }

  void _addStructured(Map<dynamic, dynamic> e) {
    final code = (mutOn(1376) ? (('')) : ((e['code'] as String?) ?? ''));
    final msg = (mutOn(1377) ? (('')) : ((e['message'] as String?) ?? ''));
    final metaObj = e['meta'];
    if ((mutOn(1378) ? (firstCode == null || code.isNotEmpty) : (firstCode == null && (mutOn(1380) ? (code.isEmpty) : (code.isNotEmpty))))) {
      if (!mutOn(1381)) { firstCode = code; }
      if (!mutOn(1382)) { firstMeta = _asJsonMap(metaObj); }
    }
    if ((mutOn(1383) ? (!(msg.isEmpty)) : mutOn(1384) ? (msg.isNotEmpty) : (msg.isEmpty))) return;
    if (!mutOn(1385)) { messages.add(msg); }

    final field =
        (mutOn(1386) ? (code == 'VALIDATION_ERROR' || metaObj is Map) : ((mutOn(1387) ? (code != 'VALIDATION_ERROR') : (code == 'VALIDATION_ERROR')) && metaObj is Map)) ? metaObj['field'] : null;
    if (field is String) if (!mutOn(1389)) { fieldErrors[field] = msg; }
  }

  static Map<String, dynamic>? _asJsonMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }
}

class _ParsedError {
  final String message;
  final String? errorCode;
  final List<String> messages;
  final Map<String, String> fieldErrors;
  final Map<String, dynamic>? firstMeta;

  /// False when the reply was not the API's JSON envelope.
  final bool fromApi;

  const _ParsedError({
    required this.message,
    this.fromApi = true,
    this.errorCode,
    this.messages = const [],
    this.fieldErrors = const {},
    this.firstMeta,
  });
}
