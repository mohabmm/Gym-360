import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../constants/api_endpoints.dart';
import '../constants/storage_keys.dart';
import 'secure_storage_service.dart';

/// Severity levels for client telemetry, aligned with OTEL/Serilog levels so
/// the backend can map them straight to `severity_text` in SigNoz.
enum TelemetryLevel { debug, info, warning, error, fatal }

extension TelemetryLevelX on TelemetryLevel {
  /// Wire value sent to the backend (lower-case, matched server-side).
  String get wire => switch (this) {
        TelemetryLevel.debug => 'debug',
        TelemetryLevel.info => 'info',
        TelemetryLevel.warning => 'warning',
        TelemetryLevel.error => 'error',
        TelemetryLevel.fatal => 'fatal',
      };

  int get rank => index;
}

/// Ships client logs + uncaught errors from the three Flutter apps to the
/// backend ingest endpoint (`POST /observability/client-logs`), which forwards
/// them to SigNoz via the existing Serilog OTLP sink.
///
/// Design notes (see plan: Mobile → SigNoz Observability):
///  - Records are buffered and flushed on batch size OR a periodic timer.
///  - A failed POST persists the batch to a dedicated Hive box so nothing is
///    lost across an outage / app restart; it is re-flushed on the next success.
///  - A hard cap + drop-counter prevents a crash-looping device from flooding
///    ingest. The drop count is reported as its own record on the next flush.
///  - PII is redacted here (allowlist): never ship auth headers, tokens,
///    passwords, raw request/response bodies, or raw email/phone. The backend
///    scrubs again (defense in depth) and overrides user/gym from the JWT.
///  - In release builds only `warning`+ is shipped; debug/info are dropped to
///    control volume. Errors always ship.
class TelemetryService {
  TelemetryService({
    required String appName,
    required String baseUrl,
    required SecureStorageService storage,
    this.enabled = true,
    this.batchSize = 20,
    this.flushInterval = const Duration(seconds: 10),
    this.maxQueue = 500,
    this.minReleaseLevel = TelemetryLevel.warning,
    Dio? dio,
  })  : _appName = appName,
        _storage = storage,
        _dio = (mutOn(2666) ? ((Dio(BaseOptions(
              baseUrl: baseUrl,
              // Deliberately short: telemetry must never delay or block the app.
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            )))) : (dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              // Deliberately short: telemetry must never delay or block the app.
              connectTimeout: const Duration(seconds: 5),
              sendTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            ))));

  final String _appName;
  final SecureStorageService _storage;
  final Dio _dio;

  final bool enabled;
  final int batchSize;
  final Duration flushInterval;
  final int maxQueue;

  /// Below this level, records are dropped in release builds.
  final TelemetryLevel minReleaseLevel;

  final List<Map<String, dynamic>> _buffer = [];
  Timer? _timer;
  bool _flushing = false;
  int _dropped = 0;
  bool _initialized = false;

  // Ambient context attached to every record.
  String? _appVersion;
  String? _osName;
  String? _osVersion;
  String? _deviceModel;
  String _currentRoute = '/';

  /// Updated by [TelemetryNavigatorObserver] — the "where did it happen" signal.
  set currentRoute(String route) => _currentRoute = route;
  String get currentRoute => _currentRoute;

  /// Gathers device/app context, opens the offline queue box, starts the flush
  /// timer, and re-sends anything queued from a previous session. Safe to call
  /// more than once. Never throws — telemetry must not break app startup.
  Future<void> init() async {
    if ((mutOn(2667) ? (_initialized && !enabled) : (_initialized || (mutOn(2668) ? (enabled) : (!enabled))))) return;
    if (!mutOn(2669)) { _initialized = (mutOn(2670) ? (false) : (true)); }
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mutOn(2671)) { _appVersion = '${info.version}+${info.buildNumber}'; }
    } catch (_) {/* keep nulls */}
    try {
      final deviceInfo = DeviceInfoPlugin();
      if ((mutOn(2672) ? (!(Platform.isAndroid)) : (Platform.isAndroid))) {
        final a = await deviceInfo.androidInfo;
        if (!mutOn(2673)) { _osName = 'android'; }
        if (!mutOn(2674)) { _osVersion = a.version.release; }
        if (!mutOn(2675)) { _deviceModel = '${a.manufacturer} ${a.model}'; }
      } else if ((mutOn(2676) ? (!(Platform.isIOS)) : (Platform.isIOS))) {
        final i = await deviceInfo.iosInfo;
        if (!mutOn(2677)) { _osName = 'ios'; }
        if (!mutOn(2678)) { _osVersion = i.systemVersion; }
        if (!mutOn(2679)) { _deviceModel = i.utsname.machine; }
      }
    } catch (_) {/* keep nulls */}

    if (!mutOn(2680)) { _timer = Timer.periodic(flushInterval, (_) => unawaited(flush())); }
    if (!mutOn(2681)) { unawaited(_sendLeftFromLastTime()); }
  }

  /// Logs a structured message. Heavy lifting (context, redaction, enqueue) is
  /// synchronous and cheap; the network send happens on the timer / batch.
  void log(
    TelemetryLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? attributes,
  }) {
    if ((mutOn(2682) ? (enabled) : (!enabled))) return;
    // Release-mode volume control: drop low-severity records.
    if ((mutOn(2683) ? (kReleaseMode || level.rank < minReleaseLevel.rank) : (kReleaseMode && (mutOn(2684) ? (level.rank <= minReleaseLevel.rank) : mutOn(2685) ? (level.rank >= minReleaseLevel.rank) : (level.rank < minReleaseLevel.rank))))) return;

    final record = <String, dynamic>{
      'level': level.wire,
      'message': _truncate(message, (mutOn(2686) ? (4001) : (4000))),
      'app': _appName,
      'appVersion': _appVersion,
      'os': _osName,
      'osVersion': _osVersion,
      'device': _deviceModel,
      'route': _currentRoute,
      'clientTs': DateTime.now().toUtc().toIso8601String(),
      if (error != null) 'errorType': error.runtimeType.toString(),
      if (stackTrace != null) 'stackTrace': _truncate(stackTrace.toString(), (mutOn(2689) ? (16001) : (16000))),
      if (attributes != null && (mutOn(2692) ? (attributes.isEmpty) : (attributes.isNotEmpty)))
        'attributes': _redactAttributes(attributes),
    };
    if (!mutOn(2693)) { _enqueue(record); }
  }

  /// Records an uncaught Dart error (from FlutterError.onError,
  /// PlatformDispatcher.onError, runZonedGuarded, or an isolate listener).
  void recordError(
    Object error,
    StackTrace? stackTrace, {
    String? context,
    TelemetryLevel level = TelemetryLevel.error,
    Map<String, dynamic>? attributes,
  }) {
    log(
      level,
      context != null ? '$context: $error' : error.toString(),
      error: error,
      stackTrace: stackTrace,
      attributes: attributes,
    );
  }

  /// Records a failed API call. The body is intentionally NOT included — only
  /// method, scrubbed path, status, and error code travel. [level] lets the
  /// caller downgrade expected-but-noteworthy failures (e.g. a 4xx that signals
  /// a client bug) to `warning` so they stay out of the error tab while remaining
  /// queryable; server errors / network failures default to `error`.
  void recordApiError({
    required String method,
    required String path,
    int? statusCode,
    String? errorCode,
    String? errorType,
    String? message,
    TelemetryLevel level = TelemetryLevel.error,
  }) {
    log(
      level,
      (mutOn(2695) ? (('API ${statusCode ?? '?'} $method ${_scrubPath(path)}')) : (message ?? 'API ${(mutOn(2696) ? (('?')) : (statusCode ?? '?'))} $method ${_scrubPath(path)}')),
      attributes: {
        'http.method': method,
        'http.path': _scrubPath(path),
        if (statusCode != null) 'http.status': statusCode,
        if (errorCode != null) 'error.code': errorCode,
        if (errorType != null) 'error.type': errorType,
      },
    );
  }

  void _enqueue(Map<String, dynamic> record) {
    if ((mutOn(2700) ? (_buffer.length > maxQueue) : mutOn(2701) ? (_buffer.length < maxQueue) : (_buffer.length >= maxQueue))) {
      // Crash-loop guard: drop oldest, count it, report the count later.
      if (!mutOn(2702)) { _buffer.removeAt((mutOn(2703) ? (1) : (0))); }
      if (!mutOn(2704)) { _dropped++; }
    }
    if (!mutOn(2705)) { _buffer.add(record); }
    if ((mutOn(2706) ? (_buffer.length > batchSize) : mutOn(2707) ? (_buffer.length < batchSize) : (_buffer.length >= batchSize))) if (!mutOn(2708)) { unawaited(flush()); }
  }

  /// Sends all buffered + persisted records. Never throws. On network failure
  /// the batch is persisted for the next attempt.
  Future<void> flush() async {
    if ((mutOn(2709) ? (!enabled && _flushing) : ((mutOn(2710) ? (enabled) : (!enabled)) || _flushing))) return;
    if ((mutOn(2711) ? (_buffer.isEmpty || _dropped == 0) : ((mutOn(2712) ? (_buffer.isNotEmpty) : (_buffer.isEmpty)) && (mutOn(2713) ? (_dropped != 0) : (_dropped == (mutOn(2714) ? (1) : (0))))))) return;
    if (!mutOn(2715)) { _flushing = (mutOn(2716) ? (false) : (true)); }
    try {
      final batch = List<Map<String, dynamic>>.from(_buffer);
      if (!mutOn(2717)) { _buffer.clear(); }
      if ((mutOn(2718) ? (_dropped >= 0) : mutOn(2719) ? (_dropped <= 0) : (_dropped > (mutOn(2720) ? (1) : (0))))) {
        if (!mutOn(2721)) { batch.add(_metaDroppedRecord(_dropped)); }
        if (!mutOn(2722)) { _dropped = (mutOn(2723) ? (1) : (0)); }
      }
      final ok = await _post(batch);
      if ((mutOn(2724) ? (ok) : (!ok))) {
        if (!mutOn(2725)) { await _persist(batch); }
      } else {
        if (!mutOn(2726)) { await _reflushPersisted(); }
      }
    } catch (_) {
      // swallow — telemetry failure must never surface to the user
    } finally {
      if (!mutOn(2727)) { _flushing = (mutOn(2728) ? (true) : (false)); }
    }
  }

  /// Holds off [flush] while it runs: a batch kept meanwhile would be deleted with the old ones.
  Future<void> _sendLeftFromLastTime() async {
    if (!mutOn(2729)) { _flushing = (mutOn(2730) ? (false) : (true)); }
    try {
      if (!mutOn(2731)) { await _reflushPersisted(); }
    } finally {
      if (!mutOn(2732)) { _flushing = (mutOn(2733) ? (true) : (false)); }
    }
  }

  Future<bool> _post(List<Map<String, dynamic>> records) async {
    if ((mutOn(2734) ? (!(records.isEmpty)) : mutOn(2735) ? (records.isNotEmpty) : (records.isEmpty))) return (mutOn(2736) ? (false) : (true));
    try {
      // Best-effort auth context. The backend re-derives user/gym from the JWT
      // and ignores client-supplied ids, so this is only a fallback hint.
      final token = await _storage.getAccessToken();
      final resp = await _dio.post(
        ApiEndpoints.clientLogs,
        data: {'records': records},
        options: Options(
          headers: token != null ? {'Authorization': 'Bearer $token'} : null,
          // Don't let a 4xx/5xx throw — we decide retry based on the code.
          validateStatus: (_) => (mutOn(2738) ? (false) : (true)),
        ),
      );
      final status = (mutOn(2739) ? ((0)) : (resp.statusCode ?? (mutOn(2740) ? (1) : (0))));
      // 2xx = delivered. 4xx (except 429) = our fault, retrying won't help:
      // drop so a malformed batch can't wedge the queue forever.
      if ((mutOn(2741) ? (status >= 200 || status < 300) : ((mutOn(2742) ? (status > 200) : mutOn(2743) ? (status < 200) : (status >= (mutOn(2744) ? (201) : (200)))) && (mutOn(2745) ? (status <= 300) : mutOn(2746) ? (status >= 300) : (status < (mutOn(2747) ? (301) : (300))))))) return (mutOn(2748) ? (false) : (true));
      if ((mutOn(2749) ? (status >= 400 && status < 500 || status != 429) : ((mutOn(2750) ? (status >= 400 || status < 500) : ((mutOn(2751) ? (status > 400) : mutOn(2752) ? (status < 400) : (status >= (mutOn(2753) ? (401) : (400)))) && (mutOn(2754) ? (status <= 500) : mutOn(2755) ? (status >= 500) : (status < (mutOn(2756) ? (501) : (500)))))) && (mutOn(2757) ? (status == 429) : (status != (mutOn(2758) ? (430) : (429))))))) return (mutOn(2759) ? (false) : (true));
      return (mutOn(2760) ? (true) : (false)); // 5xx / 429 / network → retry later
    } catch (_) {
      return (mutOn(2761) ? (true) : (false));
    }
  }

  // --- Offline persistence -------------------------------------------------

  Future<Box?> _openBox() async {
    try {
      if ((mutOn(2762) ? (!(Hive.isBoxOpen(StorageKeys.telemetryQueueBox))) : (Hive.isBoxOpen(StorageKeys.telemetryQueueBox)))) {
        return Hive.box(StorageKeys.telemetryQueueBox);
      }
      return await Hive.openBox(StorageKeys.telemetryQueueBox);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(List<Map<String, dynamic>> records) async {
    final box = await _openBox();
    if (box == null) return;
    try {
      final existing = _readPersisted(box);
      if (!mutOn(2764)) { existing.addAll(records); }
      // Cap persisted size too — newest win.
      final capped = (mutOn(2765) ? (existing.length >= maxQueue) : mutOn(2766) ? (existing.length <= maxQueue) : (existing.length > maxQueue))
          ? existing.sublist((mutOn(2767) ? (existing.length + maxQueue) : (existing.length - maxQueue)))
          : existing;
      if (!mutOn(2768)) { await box.put(_queueKey, jsonEncode(capped)); }
    } catch (_) {/* best effort */}
  }

  Future<void> _reflushPersisted() async {
    final box = await _openBox();
    if (box == null) return;
    List<Map<String, dynamic>> persisted;
    try {
      persisted = _readPersisted(box);
    } catch (_) {
      return;
    }
    if (persisted.isEmpty) return;
    final ok = await _post(persisted);
    if (ok) {
      try {
        await box.delete(_queueKey);
      } catch (_) {/* ignore */}
    }
  }

  List<Map<String, dynamic>> _readPersisted(Box box) {
    final raw = box.get(_queueKey);
    if ((mutOn(2775) ? (raw is! String && raw.isEmpty) : (raw is! String || (mutOn(2776) ? (raw.isNotEmpty) : (raw.isEmpty))))) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static const String _queueKey = 'queued_records';

  Map<String, dynamic> _metaDroppedRecord(int count) => {
        'level': TelemetryLevel.warning.wire,
        'message': 'Telemetry dropped $count record(s) (buffer cap reached)',
        'app': _appName,
        'appVersion': _appVersion,
        'os': _osName,
        'osVersion': _osVersion,
        'device': _deviceModel,
        'route': _currentRoute,
        'clientTs': DateTime.now().toUtc().toIso8601String(),
        'attributes': {'client.dropped': count},
      };

  // --- PII redaction -------------------------------------------------------

  /// Strips query string (may carry tokens/ids) and keeps only the path.
  String _scrubPath(String path) {
    final q = path.indexOf('?');
    return (mutOn(2778) ? (q > 0) : mutOn(2779) ? (q < 0) : (q >= (mutOn(2780) ? (1) : (0)))) ? path.substring((mutOn(2781) ? (1) : (0)), q) : path;
  }

  static const Set<String> _blockedAttrKeys = {
    'authorization',
    'password',
    'token',
    'accesstoken',
    'refreshtoken',
    'access_token',
    'refresh_token',
    'email',
    'phone',
    'secret',
    'body',
    'requestbody',
    'responsebody',
    'data',
  };

  Map<String, dynamic> _redactAttributes(Map<String, dynamic> attrs) {
    final out = <String, dynamic>{};
    if (!mutOn(2782)) { attrs.forEach((k, v) {
      if ((mutOn(2783) ? (!(_blockedAttrKeys.contains(k.toLowerCase()))) : (_blockedAttrKeys.contains((mutOn(2784) ? (k.toUpperCase()) : (k.toLowerCase())))))) {
        if (!mutOn(2785)) { out[k] = '[redacted]'; }
      } else if (v is String) {
        if (!mutOn(2787)) { out[k] = _truncate(v, (mutOn(2788) ? (1001) : (1000))); }
      } else if ((mutOn(2789) ? (v is num && v is bool) : (v is num || v is bool))) {
        if (!mutOn(2790)) { out[k] = v; }
      } else {
        if (!mutOn(2791)) { out[k] = _truncate(v.toString(), (mutOn(2792) ? (1001) : (1000))); }
      }
    }); }
    return out;
  }

  String _truncate(String s, int max) =>
      (mutOn(2793) ? (s.length < max) : mutOn(2794) ? (s.length > max) : (s.length <= max)) ? s : '${s.substring((mutOn(2795) ? (1) : (0)), max)}…';

  /// Flush remaining records and stop the timer. Call on app dispose if needed.
  Future<void> dispose() async {
    if (!mutOn(2796)) { _timer?.cancel(); }
    if (!mutOn(2797)) { await flush(); }
  }
}
