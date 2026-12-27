import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// In-memory stand-in so the interceptor never touches the platform keychain.
class _FakeStorage extends SecureStorageService {
  String? accessToken;
  String? refreshToken;
  int clearTokensCalls = 0;
  bool failReads = false;
  bool failClear = false;

  @override
  Future<String?> getAccessToken() async {
    if (failReads) throw StateError('stored token cannot be decrypted');
    return accessToken;
  }

  @override
  Future<String?> getRefreshToken() async {
    if (failReads) throw StateError('stored token cannot be decrypted');
    return refreshToken;
  }

  @override
  Future<String?> getCurrentGymId() async {
    if (failReads) throw StateError('stored gym cannot be decrypted');
    return 'gym-1';
  }

  @override
  Future<void> clearTokens() async {
    clearTokensCalls++;
    if (failClear) throw StateError('stored tokens cannot be deleted');
    accessToken = null;
    refreshToken = null;
  }
}

/// Answers every request with 401 and records the paths it saw.
class _Always401Adapter implements HttpClientAdapter {
  final List<String> paths = [];
  final List<Map<String, dynamic>> headers = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add(options.path);
    headers.add(options.headers);
    return ResponseBody.fromString(
      jsonEncode({
        'data': null,
        'errors': [
          {'code': 'User.InvalidCredentials', 'message': 'bad credentials'}
        ],
      }),
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeStorage storage;
  late _Always401Adapter adapter;
  late Dio dio;
  late int invalidatedCalls;

  setUp(() {
    storage = _FakeStorage();
    adapter = _Always401Adapter();
    invalidatedCalls = 0;
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(AuthInterceptor(
      storage: storage,
      dio: dio,
      onAuthInvalidated: () async => invalidatedCalls++,
    ));
  });

  test('401 from login is a credential error, not an expired session',
      () async {
    await expectLater(
      dio.post(ApiEndpoints.login, data: {'email': 'a@b.c', 'password': 'x'}),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );

    expect(invalidatedCalls, 0);
    expect(storage.clearTokensCalls, 0);
    expect(adapter.paths, [ApiEndpoints.login]);
  });

  test('401 from a protected endpoint without a refresh token signs out',
      () async {
    storage.accessToken = 'expired-access';

    await expectLater(
      dio.get(ApiEndpoints.profile),
      throwsA(isA<DioException>()),
    );

    expect(invalidatedCalls, 1);
    expect(storage.clearTokensCalls, 1);
  });

  // Nothing is stored and the server refuses the request: the app still has to hear that
  // there is no session, or a screen that thinks it is signed in stays on errors for good.
  test('401 with no login stored still sends the app back to the login screen', () async {
    await expectLater(
      dio.get(ApiEndpoints.profile),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );

    expect(invalidatedCalls, 1);
  });

  // The store threw while the tokens were being dropped, so the app never heard that the
  // session had ended and stayed on screens full of errors.
  test('a login that cannot be deleted still sends the app back to the login screen', () async {
    storage
      ..accessToken = 'expired-access'
      ..failClear = true;

    await expectLater(
      dio.get(ApiEndpoints.profile).timeout(const Duration(seconds: 2)),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );

    expect(storage.clearTokensCalls, 1);
    expect(invalidatedCalls, 1);
  });

  test('a storage that cannot be read still sends the request and lets it fail, without hanging',
      () async {
    storage.failReads = true;
    dio.interceptors.add(GymIdInterceptor(storage: storage));

    await expectLater(
      dio.get('/api/v1/trainers/me/dashboard')
          .timeout(const Duration(seconds: 2)),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );
    expect(adapter.paths, ['/api/v1/trainers/me/dashboard']);
    expect(adapter.headers.single.keys, isNot(contains('X-Gym-Id')));
    expect(invalidatedCalls, 1, reason: 'no readable login is left, so the app goes to the login screen');
  });
}
