import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'net_status.dart';
import 'net_world.dart';
import 'unreachable_exception.dart';

/// Knows whether Gym 360 can be reached, and if not, why. The phone's own "connected" sign is not
/// enough: a gym's Wi-Fi without internet says connected too. So the world is asked when the phone's
/// network changes and when a request fails, and every few seconds while something is wrong; a phone
/// with a good net is left alone.
class NetMonitor extends StateNotifier<NetStatus> {
  static const askAgainAfter = Duration(seconds: 5);

  /// Going from the Wi-Fi to the phone's own data loses the network for a moment.
  static const _moment = Duration(seconds: 2);

  final NetWorld _world;
  StreamSubscription<bool>? _changes;
  Future<NetStatus>? _asking;
  Timer? _next;
  int _answers = 0;
  bool _away = false;

  NetMonitor(this._world) : super(NetStatus.online);

  /// Requests may still be on their way when the app itself is closed.
  NetStatus get status => mounted ? state : NetStatus.online;

  /// Starts once the app is on screen. Until then nothing is asked, and nothing is claimed.
  Future<void> watch() async {
    if (_changes != null) return;
    _changes = _world.networkChanges.listen(_networkChanged);
    await _world.open();
    await _ask();
  }

  void _networkChanged(bool connected) => connected ? unawaited(_ask()) : _askIn(_moment);

  /// Any answer from Gym 360 itself, a refusal too.
  void requestAnswered() {
    _answers++;
    _becomes(NetStatus.online);
  }

  bool get _isWatching => mounted && _changes != null;

  /// A request got no answer: what is in the way ([NetStatus.online] when nothing is, and it was only
  /// that request).
  Future<NetStatus> requestFailed() async {
    if (_isWatching && status.isOnline) return _ask();
    return status;
  }

  void appLeft() {
    _away = true;
    _next?.cancel();
  }

  void appBack() {
    _away = false;
    if (!state.isOnline || !_world.hasNetwork) unawaited(_ask());
  }

  /// The answer to [ask], unless the app is found to be cut off first: then an [UnreachableException]
  /// at once, for whoever can go on without the server instead of waiting. Known to be cut off
  /// already, nothing is sent.
  Future<T> unlessCutOff<T>(Future<T> Function() ask) {
    if (!state.isOnline) return Future.error(UnreachableException(state));
    final first = Completer<T>();
    final stop = addListener((now) {
      if (!now.isOnline && !first.isCompleted) first.completeError(UnreachableException(now));
    });
    ask().then(
      (value) => first.isCompleted ? null : first.complete(value),
      onError: (Object error, StackTrace trace) => first.isCompleted ? null : first.completeError(error, trace),
    );
    return first.future.whenComplete(stop);
  }

  Future<NetStatus> _ask() => _asking ??= _askTheWorld().whenComplete(() => _asking = null);

  Future<NetStatus> _askTheWorld() async {
    _next?.cancel();
    final answersBefore = _answers;
    final found = await _whatIsWrong();
    // The server answered something else meanwhile: that is newer than this.
    if (mounted && _answers == answersBefore) _becomes(found);
    return mounted ? state : found;
  }

  Future<NetStatus> _whatIsWrong() async {
    final internet = _world.hasNetwork ? _world.internetAnswers() : Future.value(false);
    if (await _world.serverAnswers()) return NetStatus.online;
    if (!_world.hasNetwork) return NetStatus.noNetwork;
    if (!await internet) return NetStatus.noInternet;
    // On a weak signal one question gets lost now and then.
    return await _world.serverAnswers() ? NetStatus.online : NetStatus.serverDown;
  }

  void _becomes(NetStatus now) {
    if (!mounted) return;
    state = now;
    _next?.cancel();
    if (!now.isOnline) _askIn(askAgainAfter);
  }

  void _askIn(Duration wait) {
    _next?.cancel();
    if (_away) return;
    _next = Timer(wait, () => unawaited(_ask()));
  }

  @override
  void dispose() {
    _next?.cancel();
    unawaited(_changes?.cancel());
    _world.close();
    super.dispose();
  }
}
