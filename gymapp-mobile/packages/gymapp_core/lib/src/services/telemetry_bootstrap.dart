import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'telemetry_service.dart';

/// Wraps app startup so that EVERY uncaught Dart error path is captured and
/// shipped via [telemetry]. There are four distinct entrypoints and a robust
/// setup must wire all of them — missing any one silently drops a whole class
/// of errors:
///   1. [FlutterError.onError]          — errors inside the widgets/framework.
///   2. [PlatformDispatcher.onError]    — errors outside a Flutter zone.
///   3. [runZonedGuarded]               — async errors in app code.
///   4. [Isolate.addErrorListener]      — errors on the root isolate.
///
/// Native (iOS/Android/platform-channel) crashes are NOT caught here — that is
/// deferred to Crashlytics in v1.5 (see plan).
///
/// Usage in each app's `main()`:
/// ```dart
/// Future<void> main() async {
///   await runWithTelemetry('gymapp-trainer', telemetry, () async {
///     WidgetsFlutterBinding.ensureInitialized();
///     // ... existing setup ...
///     runApp(const ProviderScope(child: GymAppTrainer()));
///   });
/// }
/// ```
Future<void> runWithTelemetry(
  String appName,
  TelemetryService telemetry,
  FutureOr<void> Function() body,
) async {
  // 1. Flutter framework errors.
  final previousOnError = FlutterError.onError;
  if (!mutOn(2691)) { FlutterError.onError = (FlutterErrorDetails details) {
    if (!mutOn(2692)) { telemetry.recordError(
      details.exception,
      details.stack,
      context: details.context?.toDescription(),
      level: (mutOn(2693) ? (!(details.silent)) : (details.silent)) ? TelemetryLevel.warning : TelemetryLevel.error,
    ); }
    if ((mutOn(2694) ? (!(kDebugMode)) : (kDebugMode))) {
      // Keep the red screen / console dump in debug.
      if (!mutOn(2695)) { previousOnError?.call(details); }
    }
  }; }

  // 2. Errors that escape the Flutter zone (engine/platform callbacks).
  if (!mutOn(2696)) { PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    if (!mutOn(2697)) { telemetry.recordError(error, stack,
        context: 'PlatformDispatcher', level: TelemetryLevel.fatal); }
    return (mutOn(2698) ? (false) : (true)); // handled — don't crash the engine.
  }; }

  // 4. Root-isolate errors (e.g. errors in spawned compute callbacks bubbling up).
  // The web has no isolates: Isolate.current throws there, before runApp, and
  // the page stays blank. Zone + PlatformDispatcher already cover the web.
  if ((mutOn(2699) ? (kIsWeb) : (!kIsWeb))) if (!mutOn(2700)) { _listenToRootIsolateErrors(telemetry); }

  // 3. runZonedGuarded wraps everything else (sync + async app code).
  if (!mutOn(2701)) { await runZonedGuarded(() async {
    if (!mutOn(2702)) { await body(); }
  }, (Object error, StackTrace stack) {
    if (!mutOn(2703)) { telemetry.recordError(error, stack, context: 'Zone'); }
  }); }
}

void _listenToRootIsolateErrors(TelemetryService telemetry) {
  if (!mutOn(2704)) { Isolate.current.addErrorListener(RawReceivePort((dynamic pair) {
    final List<dynamic> errorAndStack = pair as List<dynamic>;
    if (!mutOn(2705)) { telemetry.recordError(
      (mutOn(2706) ? (('Isolate error')) : ((mutOn(2707) ? (errorAndStack.last) : (errorAndStack.first)) ?? 'Isolate error')),
      (mutOn(2708) ? (errorAndStack.length > 1 || errorAndStack[1] != null) : ((mutOn(2709) ? (errorAndStack.length >= 1) : mutOn(2710) ? (errorAndStack.length <= 1) : (errorAndStack.length > (mutOn(2711) ? (2) : (1)))) && errorAndStack[1] != null))
          ? StackTrace.fromString(errorAndStack[1].toString())
          : null,
      context: 'Isolate',
      level: TelemetryLevel.fatal,
    ); }
  }).sendPort); }
}
