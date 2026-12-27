import 'dart:convert';
import 'dart:io';

/// The server's end of a live (SignalR) connection, on this computer: it accepts connections,
/// notes what the app asks for, sends events, and can drop everyone or stay down for a while.
class FakeHubServer {
  FakeHubServer._(this._http, this.port);

  static const _end = '\x1e';

  HttpServer _http;
  final int port;
  final _sockets = <WebSocket>[];

  /// The hub paths asked for, and the token each connection came with.
  final connections = <(String, String?)>[];

  /// The hub methods called, in order: `JoinConversation c1`.
  final calls = <String>[];

  /// The next this many connection attempts are answered with 503.
  int refuse = 0;
  int refused = 0;

  static Future<FakeHubServer> start() async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return FakeHubServer._(http, http.port).._listen();
  }

  String get url => 'http://127.0.0.1:$port';
  int get connected => _sockets.length;

  void _listen() => _http.listen((request) async {
        if (WebSocketTransformer.isUpgradeRequest(request)) return _accept(await WebSocketTransformer.upgrade(request));
        await request.drain<void>();
        if (refuse > 0) {
          refuse--;
          refused++;
          request.response.statusCode = 503;
        } else {
          connections.add((request.uri.path, request.headers.value('authorization')));
          request.response
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'connectionId': 'c${connections.length}',
              'availableTransports': [
                {'transport': 'WebSockets', 'transferFormats': ['Text']},
              ],
            }));
        }
        await request.response.close();
      });

  void _accept(WebSocket socket) {
    socket.listen((data) {
      for (final frame in (data as String).split(_end).where((f) => f.isNotEmpty)) {
        _answer(socket, jsonDecode(frame) as Map<String, dynamic>);
      }
    }, onDone: () => _sockets.remove(socket));
  }

  void _answer(WebSocket socket, Map<String, dynamic> frame) {
    if (frame.containsKey('protocol')) {
      _sockets.add(socket);
      socket.add('{}$_end');
    } else if (frame['type'] == 1) {
      calls.add('${frame['target']} ${(frame['arguments'] as List).join(' ')}');
      socket.add('${jsonEncode({'type': 3, 'invocationId': frame['invocationId']})}$_end');
    }
  }

  void send(String event, List<Object?> arguments) {
    for (final socket in _sockets) {
      socket.add('${jsonEncode({'type': 1, 'target': event, 'arguments': arguments})}$_end');
    }
  }

  /// The network went away: every open connection is cut.
  Future<void> dropEveryone() async {
    for (final socket in [..._sockets]) {
      await socket.close();
    }
  }

  Future<void> stop() async {
    await dropEveryone();
    await _http.close(force: true);
  }
}

/// Waits until [done], for at most a few seconds.
Future<void> eventually(bool Function() done, String what) async {
  for (var i = 0; i < 300 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  if (!done()) throw StateError('did not happen: $what');
}
