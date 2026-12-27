import 'dart:async';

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

  int delayAfter(int failedTries) => delays[failedTries.clamp(0, delays.length - 1)];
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
    _hub.onreconnected(({connectionId}) => unawaited(onConnected(afterGap: true)));
  }

  final HubConnection _hub;
  final KeepTrying retry;
  final Future<void> Function({required bool afterGap}) onConnected;
  final Logger _log = Logger();

  Timer? _nextTry;
  int _failedTries = 0;
  bool _closed = false;

  bool get isConnected => _hub.state == HubConnectionState.Connected;

  /// Calls [handler] with the event's first argument, when it is an object.
  void on(String event, HubEventHandler? Function() handler) => _hub.on(event, (args) {
        final first = args == null || args.isEmpty ? null : args.first;
        if (first is Map) handler()?.call(Map<String, dynamic>.from(first));
      });

  /// Never throws: a failed try is made again later.
  Future<void> connect() async {
    if (_closed || _hub.state != HubConnectionState.Disconnected) return;
    try {
      await _hub.start();
    } catch (e) {
      _log.w('Live connection failed to start: $e');
      _tryAgainLater();
      return;
    }
    await onConnected(afterGap: _failedTries > 0);
    _failedTries = 0;
  }

  void _tryAgainLater() {
    if (_closed) return;
    _nextTry?.cancel();
    _nextTry = Timer(Duration(milliseconds: retry.delayAfter(++_failedTries)), () => unawaited(connect()));
  }

  /// Calls a server method when connected; otherwise nothing, [onConnected] makes up for it.
  Future<void> invoke(String method, String argument) async {
    if (!isConnected) return;
    try {
      await _hub.invoke(method, args: [argument]);
    } catch (e) {
      _log.w('$method failed: $e');
    }
  }

  Future<void> close() async {
    _closed = true;
    _nextTry?.cancel();
    try {
      await _hub.stop();
    } catch (_) {
      // Already gone.
    }
  }
}
