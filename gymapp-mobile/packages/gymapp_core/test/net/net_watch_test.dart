import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../support/test_net.dart';

/// Answers every request with [reply], or fails it the way [failure] says.
class _Server implements HttpClientAdapter {
  DioException Function(RequestOptions)? failure;
  ResponseBody Function() reply = _json;
  int asked = 0;

  /// An answer waits until the test says [goOn].
  bool hangs = false;
  final goOn = Completer<void>();

  static ResponseBody _json() => ResponseBody.fromString('{"data": 1}', 200, headers: _type('application/json'));

  static Map<String, List<String>> _type(String type) => {
        Headers.contentTypeHeader: [type],
      };

  void page(int status, String text) => reply = () => ResponseBody.fromString(text, status, headers: _type('text/plain'));
  void refuses(int status, String code) =>
      reply = () => ResponseBody.fromString('{"errors":[{"code":"$code","message":"No."}]}', status, headers: _type('application/json'));
  void fails(DioExceptionType type) => failure = (options) => DioException(requestOptions: options, type: type, message: 'SocketException: api.gym.example');

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    asked++;
    if (hangs) await goOn.future;
    if (failure case final failure?) throw failure(options);
    return reply();
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late TestNet net;
  late NetMonitor monitor;
  late _Server server;
  late Dio dio;

  Future<void> open(TestNet world) async {
    net = world;
    monitor = NetMonitor(net);
    addTearDown(monitor.dispose);
    await monitor.watch();
    server = _Server();
    dio = Dio(BaseOptions(baseUrl: 'https://api.gym.example'))
      ..httpClientAdapter = server
      ..interceptors.addAll([NetWatch(monitor, patience: const Duration(milliseconds: 20)), ErrorInterceptor()]);
  }

  Future<ApiException> failed() async {
    try {
      await dio.get<Object?>('/ping');
    } on DioException catch (e) {
      return e.error! as ApiException;
    }
    throw StateError('the request should have failed');
  }

  final saysInArabic = <NetStatus, (void Function(TestNet), String)>{
    NetStatus.noNetwork: ((net) => net.network = false, 'مفيش نت. جرّب تاني لما يرجع.'),
    NetStatus.noInternet: ((net) => net.internet = false, 'مفيش نت. جرّب تاني لما يرجع.'),
    NetStatus.serverDown: ((net) => net.server = false, 'السيرفر فيه مشكلة دلوقتي. جرّب تاني كمان شوية.'),
    NetStatus.online: ((net) {}, 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.'),
  };
  for (final MapEntry(key: status, value: (happens, words)) in saysInArabic.entries) {
    test('a request with no answer says what is in the way: ${status.name}', () async {
      await open(TestNet());
      happens(net);
      server.fails(DioExceptionType.connectionError);

      final error = await failed();

      expect(ConnectionErrorText.of(error, isArabic: true), words);
      expect(ConnectionErrorText.fromText('$error', isArabic: true), words, reason: 'also once it became text');
      expect(monitor.status, status);
    });
  }

  // Whoever asks "may the server have done it anyway?" (a sale, a session) goes by the code and status.
  test('a request that ran out of time in a dead net is still "no answer", with its own code', () async {
    await open(TestNet());
    net.internet = false;
    server.fails(DioExceptionType.receiveTimeout);

    final error = await failed();

    expect((error.errorCode, error.statusCode), (ConnectionErrorText.timeoutCode, 408));
    expect(ConnectionErrorText.of(error, isArabic: false), 'No internet. Connect and try again.');
  });

  test('an answer that broke off half-way is a net problem, not an unknown one', () async {
    await open(TestNet());
    net.network = false;
    server.failure = (options) => DioException(requestOptions: options, error: Exception('Connection closed before full header was received'));

    expect(ConnectionErrorText.of(await failed(), isArabic: true), 'مفيش نت. جرّب تاني لما يرجع.');
  });

  // Dec 30: the server was off and the proxy in front of it answered "404 page not found".
  for (final status in [404, 502]) {
    test('a proxy that answers $status for a stopped server is the server being down', () async {
      await open(TestNet());
      net.server = false;
      server.page(status, 'page not found');

      final error = await failed();

      expect(monitor.status, NetStatus.serverDown);
      expect(ConnectionErrorText.of(error, isArabic: true), 'السيرفر فيه مشكلة دلوقتي. جرّب تاني كمان شوية.');
      expect(error, isNot(isA<NotFoundException>()));
    });
  }

  test('a refusal of the server is an answer: the app is not cut off any more', () async {
    await open(TestNet(server: false));
    expect(monitor.status, NetStatus.serverDown);
    server.refuses(404, 'Gyms.NotFound');

    expect(await failed(), isA<NotFoundException>());
    expect(monitor.status, NetStatus.online);
  });

  test('an answer ends it too', () async {
    await open(TestNet(server: false));
    await dio.get<Object?>('/ping');

    expect(monitor.status, NetStatus.online);
  });

  test('a request the app itself took back says nothing about the net', () async {
    await open(TestNet());
    net
      ..network = false
      ..asked = 0;
    server.fails(DioExceptionType.cancel);
    await expectLater(dio.get<Object?>('/ping'), throwsA(isA<DioException>()));

    expect(net.asked, 0);
  });

  group('nobody waits for a request that has no way through:', () {
    for (final cut in [(TestNet net) => net.network = false, (TestNet net) => net.internet = false]) {
      test('known to be cut off, it is refused before it is sent', () async {
        final world = TestNet();
        cut(world);
        await open(world);

        expect(ConnectionErrorText.of(await failed(), isArabic: true), 'مفيش نت. جرّب تاني لما يرجع.');
        expect(server.asked, 0);
      });
    }

    // A gym's Wi-Fi whose line is down: the request hung for twenty seconds, and a coach's Save with it.
    test('one that hangs in a dead net ends once that is known, as one that may have arrived', () async {
      await open(TestNet());
      net.internet = false;
      server.hangs = true;

      final error = await failed().timeout(const Duration(seconds: 2));

      expect(error, isA<UnreachableException>().having((e) => e.net, 'net', NetStatus.noInternet));
      expect((error.errorCode, error.statusCode), (ConnectionErrorText.timeoutCode, 408));
    });

    test('one that is only slow is waited for', () async {
      await open(TestNet());
      server.hangs = true;
      final answer = dio.get<Object?>('/ping');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      server.goOn.complete();

      expect((await answer).statusCode, 200);
      expect(monitor.status, NetStatus.online);
    });

    test('a photo or a voice note on its way is not taken back: it fills a weak line by itself', () async {
      await open(TestNet());
      server.hangs = true;
      net.internet = false;
      final answer = dio.post<Object?>('/photo', data: FormData.fromMap({'a': 1}));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      server.goOn.complete();

      expect((await answer).statusCode, 200);
    });
  });

  // An hour after the last visit, in a basement: the first request reaches the server and is told to
  // renew the login, and the net is gone before it can.
  test('the net going while the login is renewed is told as such', () async {
    await open(TestNet());
    final api = ApiClient(baseUrl: 'https://api.gym.example', storage: _SavedLogin(), enableLogging: false, net: monitor);
    api.dio.httpClientAdapter = _NetGoesAtRenewal(net);

    final error = await api.get<Object?>(ApiEndpoints.profile, parser: (data) => data).then<Object?>((_) => null, onError: (Object e) => e);

    expect(error, isA<UnreachableException>().having((e) => e.net, 'net', NetStatus.noNetwork));
  });
}

class _SavedLogin extends SecureStorageService {
  @override
  Future<String?> getAccessToken() async => 'old-access';
  @override
  Future<String?> getRefreshToken() async => 'old-refresh';
  @override
  Future<String?> getCurrentGymId() async => 'gym-1';
}

class _NetGoesAtRenewal extends _Server {
  final TestNet _net;

  _NetGoesAtRenewal(this._net) {
    refuses(401, 'AUTH.TOKEN_EXPIRED');
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    if (options.path == ApiEndpoints.refreshToken) {
      _net.network = false;
      throw DioException.connectionError(requestOptions: options, reason: 'no net');
    }
    return super.fetch(options, requestStream, cancelFuture);
  }
}
