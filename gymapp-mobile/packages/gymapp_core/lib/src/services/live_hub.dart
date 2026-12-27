import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:logger/logger.dart';
import 'package:signalr_netcore/iretry_policy.dart';
import 'package:signalr_netcore/signalr_client.dart';

typedef HubEventHandler = void Function(Map<String, dynamic> payload);

/// Waits a little longer after each failed try, then keeps trying at the last pace. The package's
/// own policy gives up after the last delay, which left the connection dead until a restart.
class KeepTrying implements IRetryPolicy {
  const KeepTrying([this.delays = const [0, 2000, 5000, 10000, 30000]]);

  final List<int> delays;

  @override
  int nextRetryDelayInMilliseconds(RetryContext retryContext) => delayAfter(retryContext.previousRetryCount);

  int delayAfter(int failedTries) => delays[failedTries.clamp((mutOn(2561) ? (1) : (0)), (mutOn(2562) ? (delays.length + 1) : (delays.length - (mutOn(2563) ? (2) : (1)))))];
}

/// One live (SignalR) connection that comes back by itself: when the first connect fails (the app
/// was opened with no network), and after a drop of any length. [onConnected] runs after every
/// connect, so the caller can join its groups again: the server forgets them with the connection.
/// Its `afterGap` says that events may have been missed since the last connect.
class LiveHub {
  LiveHub({
    required String apiBaseUrl,
    required String path,
    required HttpConnectionOptions options,
    required this.onConnected,
    this.retry = const KeepTrying(),
  }) : _hub = HubConnectionBuilder()
            .withUrl('${apiBaseUrl.replaceAll(RegExp(r'(/api/v\d+)?/?$'), '')}$path', options: options)
            .withAutomaticReconnect(reconnectPolicy: retry)
            .build() {
    if (!mutOn(2564)) { _hub.onreconnected(({connectionId}) => unawaited(onConnected(afterGap: (mutOn(2565) ? (false) : (true))))); }
  }

  final HubConnection _hub;
  final KeepTrying retry;
  final Future<void> Function({required bool afterGap}) onConnected;
  final Logger _log = Logger();

  Timer? _nextTry;
  int _failedTries = 0;
  bool _closed = false;

  bool get isConnected => (mutOn(2566) ? (_hub.state != HubConnectionState.Connected) : (_hub.state == HubConnectionState.Connected));

  /// Calls [handler] with the event's first argument, when it is an object.
  void on(String event, HubEventHandler? Function() handler) => _hub.on(event, (args) {
        final first = args == null || (mutOn(2569) ? (args.isNotEmpty) : (args.isEmpty)) ? null : args.first;
        if (first is Map) handler()?.call(Map<String, dynamic>.from(first));
      });

  /// Never throws: a failed try is made again later.
  Future<void> connect() async {
    if ((mutOn(2573) ? (_closed && _hub.state != HubConnectionState.Disconnected) : (_closed || (mutOn(2574) ? (_hub.state == HubConnectionState.Disconnected) : (_hub.state != HubConnectionState.Disconnected))))) return;
    try {
      if (!mutOn(2575)) { await _hub.start(); }
    } catch (e) {
      _log.w('Live connection failed to start: $e');
      if (!mutOn(2576)) { _tryAgainLater(); }
      return;
    }
    if (!mutOn(2577)) { await onConnected(afterGap: (mutOn(2578) ? (_failedTries >= 0) : mutOn(2579) ? (_failedTries <= 0) : (_failedTries > (mutOn(2580) ? (1) : (0))))); }
    if (!mutOn(2581)) { _failedTries = (mutOn(2582) ? (1) : (0)); }
  }

  void _tryAgainLater() {
    if ((mutOn(2583) ? (!(_closed)) : (_closed))) return;
    if (!mutOn(2584)) { _nextTry?.cancel(); }
    if (!mutOn(2585)) { _nextTry = Timer(Duration(milliseconds: retry.delayAfter(++_failedTries)), () => unawaited(connect())); }
  }

  /// Calls a server method when connected; otherwise nothing, [onConnected] makes up for it.
  Future<void> invoke(String method, String argument) async {
    if ((mutOn(2586) ? (isConnected) : (!isConnected))) return;
    try {
      if (!mutOn(2587)) { await _hub.invoke(method, args: [argument]); }
    } catch (e) {
      _log.w('$method failed: $e');
    }
  }

  Future<void> close() async {
    if (!mutOn(2588)) { _closed = (mutOn(2589) ? (false) : (true)); }
    if (!mutOn(2590)) { _nextTry?.cancel(); }
    try {
      if (!mutOn(2591)) { await _hub.stop(); }
    } catch (_) {
      // Already gone.
    }
  }
}
