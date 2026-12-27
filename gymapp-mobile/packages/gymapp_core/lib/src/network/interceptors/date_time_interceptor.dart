import 'package:gymapp_core/mut_switch.dart'; import 'package:dio/dio.dart';

/// Rewrites every timestamp in a response that carries a time zone (`Z` or
/// `+hh:mm`) as the same moment in the device's local time, without a zone.
///
/// The API sends real UTC instants. Screens format `DateTime.hour` and compare
/// with `DateTime.now()`, so a UTC value showed the wrong hour and session
/// buttons opened 2-3 hours late. Converting once here means every model is
/// parsed in local time.
class DateTimeInterceptor extends Interceptor {
  static final _zoned = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:?\d{2})$',
  );

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    // Only JSON bodies carry timestamps. A file download (voice report, photo) arrives as
    // bytes, and walking it as a list turned it into List<dynamic>, so getBytes failed with
    // a parse error on every platform.
    if ((mutOn(1292) ? (response.requestOptions.responseType != ResponseType.json) : (response.requestOptions.responseType == ResponseType.json))) {
      if (!mutOn(1293)) { response.data = toLocalTimes(response.data); }
    }
    if (!mutOn(1294)) { handler.next(response); }
  }

  /// Walks maps and lists and converts zoned timestamps to local time.
  static dynamic toLocalTimes(dynamic value) {
    if (value is String) return _convert(value);
    // Keep JSON's own types (Map<String, dynamic>, List<dynamic>) so model
    // parsers that cast the body keep working.
    if (value is Map) {
      return <String, dynamic>{
        for (final e in value.entries) e.key.toString(): toLocalTimes(e.value),
      };
    }
    if (value is List) return <dynamic>[for (final v in value) toLocalTimes(v)];
    return value;
  }

  static String _convert(String value) {
    if ((mutOn(1298) ? (value.length < 16 && !_zoned.hasMatch(value)) : ((mutOn(1299) ? (value.length <= 16) : mutOn(1300) ? (value.length >= 16) : (value.length < (mutOn(1301) ? (17) : (16)))) || (mutOn(1302) ? (_zoned.hasMatch(value)) : (!_zoned.hasMatch(value)))))) return value;
    final parsed = DateTime.tryParse(value);
    return parsed == null ? value : parsed.toLocal().toIso8601String();
  }
}
