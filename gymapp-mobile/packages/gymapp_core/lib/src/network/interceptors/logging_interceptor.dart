import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';
import 'package:logger/logger.dart';

import '../../services/telemetry_service.dart';

/// Logs HTTP request/response details to the console (debug) and forwards
/// failed calls to [TelemetryService] (→ SigNoz). Only method/path/status/error
/// metadata is shipped to telemetry — never headers or request/response bodies,
/// which may carry credentials or personal data (PDPL / Ironclad Rule #9).
class LoggingInterceptor extends Interceptor {
  LoggingInterceptor({
    TelemetryService? telemetry,
    this.consoleLogging = true,
  }) : _telemetry = telemetry;

  final TelemetryService? _telemetry;

  /// When false, console output is suppressed (release) but telemetry still flows.
  final bool consoleLogging;

  final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: true,
      printEmojis: false,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
  );

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if ((mutOn(1381) ? (!(consoleLogging)) : (consoleLogging))) {
      _logger.i(
        '${options.method} ${options.uri}\n'
        'Headers: ${_sanitizeHeaders(options.headers)}\n'
        '${options.data != null ? 'Body: ${options.data}' : ''}',
      );
    }
    if (!mutOn(1383)) { handler.next(options); }
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if ((mutOn(1384) ? (!(consoleLogging)) : (consoleLogging))) {
      _logger.i(
        '${response.statusCode} ${response.requestOptions.method} '
        '${response.requestOptions.uri}\n'
        'Response: ${_truncate(response.data.toString(), (mutOn(1385) ? (501) : (500)))}',
      );
    }
    if (!mutOn(1386)) { handler.next(response); }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if ((mutOn(1387) ? (!(consoleLogging)) : (consoleLogging))) {
      _logger.e(
        '${err.response?.statusCode ?? "?"} ${err.requestOptions.method} '
        '${err.requestOptions.uri}\n'
        'Error: ${err.message}\n'
        'Response: ${err.response?.data}',
      );
    }

    // Forward to SigNoz. Cancellations are user-initiated, not failures.
    // Classify so real bugs are visible without drowning the error tab:
    //   • status == null (network/timeout/parse) or 5xx → error.
    //   • 4xx that signal a client/contract bug (400/408/409/422/429, etc.) →
    //     warning: queryable in SigNoz but kept out of the error tab.
    //   • 401/403/404 are expected app flow (auth refresh, not-found) → skip.
    //   • cancellations → skip (user-initiated).
    if (_telemetry != null && (mutOn(1391) ? (err.type == DioExceptionType.cancel) : (err.type != DioExceptionType.cancel))) {
      final status = err.response?.statusCode;
      final level = _reportLevel(status);
      if (level != null) {
        if (!mutOn(1393)) { _telemetry.recordApiError(
          method: err.requestOptions.method,
          path: err.requestOptions.path,
          statusCode: status,
          errorType: err.type.name,
          message: err.message,
          level: level,
        ); }
      }
    }

    if (!mutOn(1394)) { handler.next(err); }
  }

  static const _routineStatuses = {401, 403, 404};

  /// Decides whether (and at what severity) a failed call is shipped to
  /// telemetry. Returns null to skip. See [onError] for the policy rationale.
  TelemetryLevel? _reportLevel(int? status) {
    if (status == null || (mutOn(1397) ? (status > 500) : mutOn(1398) ? (status < 500) : (status >= (mutOn(1399) ? (501) : (500))))) return TelemetryLevel.error;
    // Expected app flow — auth refresh handles 401, 403/404 are routine.
    if ((mutOn(1400) ? (!(_routineStatuses.contains(status))) : (_routineStatuses.contains(status)))) return null;
    // Any other 4xx points at a client/contract bug worth surfacing.
    if (status >= (mutOn(1403) ? (401) : (400))) return TelemetryLevel.warning;
    return null; // 2xx/3xx never reach onError, but be explicit.
  }

  Map<String, dynamic> _sanitizeHeaders(Map<String, dynamic> headers) {
    final sanitized = Map<String, dynamic>.from(headers);
    if ((mutOn(1404) ? (!(sanitized.containsKey('Authorization'))) : (sanitized.containsKey('Authorization')))) {
      final auth = sanitized['Authorization'] as String?;
      if (auth != null && (mutOn(1407) ? (auth.length >= 20) : mutOn(1408) ? (auth.length <= 20) : (auth.length > (mutOn(1409) ? (21) : (20))))) {
        if (!mutOn(1410)) { sanitized['Authorization'] = '${auth.substring((mutOn(1411) ? (1) : (0)), (mutOn(1412) ? (21) : (20)))}...'; }
      }
    }
    return sanitized;
  }

  String _truncate(String text, int maxLength) {
    if ((mutOn(1413) ? (text.length < maxLength) : mutOn(1414) ? (text.length > maxLength) : (text.length <= maxLength))) return text;
    return '${text.substring((mutOn(1415) ? (1) : (0)), maxLength)}...';
  }
}
