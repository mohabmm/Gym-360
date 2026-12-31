import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The phone's network and what is behind it, set by the test instead of the real world.
class TestNet implements NetWorld {
  bool network;
  bool internet;
  bool server;

  /// The server is stopped, and the proxy in front of it answers in its place.
  bool answersPagesOnly = false;

  /// How often the server and the internet were asked.
  int asked = 0;
  int internetAsked = 0;

  /// Questions to the server that get lost on the way, though it works.
  int missesNext = 0;

  /// When set, the server's answer waits for it.
  Completer<void>? slowly;

  final _changes = StreamController<bool>.broadcast();

  TestNet({this.network = true, this.internet = true, this.server = true});

  @override
  bool get hasNetwork => network;

  @override
  Stream<bool> get networkChanges => _changes.stream;

  @override
  Future<void> open() async {}

  @override
  void close() => unawaited(_changes.close());

  @override
  Future<bool> serverAnswers() async {
    asked++;
    await slowly?.future;
    if (missesNext > 0) {
      missesNext--;
      return false;
    }
    return network && internet && server && !answersPagesOnly;
  }

  @override
  Future<bool> internetAnswers() async {
    internetAsked++;
    return network && internet;
  }

  /// The phone loses its network (a basement, flight mode), and says so.
  void drop() => _tell(false);

  /// The phone is on a network again, and says so.
  void join() => _tell(true);

  void _tell(bool connected) {
    network = connected;
    _changes.add(connected);
  }
}

/// The way from the app to [_server]: nothing passes while the [_net] is cut.
class ThroughNet implements HttpClientAdapter {
  final HttpClientAdapter _server;
  final TestNet _net;

  ThroughNet(this._net, this._server);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    // On a network that leads nowhere a request hangs until it runs out of time.
    if (_net.network && !_net.internet) await Completer<void>().future;
    if (!_net.network || !_net.server) throw DioException.connectionError(requestOptions: options, reason: 'no way through');
    try {
      return await _server.fetch(options, requestStream, cancelFuture);
    } on DioException catch (e) {
      // A real one is always about the request that was sent.
      throw e.copyWith(requestOptions: options);
    }
  }

  @override
  void close({bool force = false}) => _server.close(force: force);
}
