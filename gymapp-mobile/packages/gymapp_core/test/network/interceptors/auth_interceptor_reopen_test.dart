import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What happens when someone reopens the app after the access token ran out: the first
/// screen sends several requests at once, and all of them come back 401 together.

class _FakeStorage extends SecureStorageService {
  String? accessToken = 'old-access';
  String? refreshToken = 'old-refresh';
  int clearTokensCalls = 0;

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<void> saveTokens({required AccessToken accessToken, required RefreshToken refreshToken}) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    clearTokensCalls++;
    accessToken = null;
    refreshToken = null;
  }
}

enum _RefreshMode { works, rejected, offline, serverRestarting }

/// A small stand-in for the API: the old access token is expired, the old refresh token
/// works exactly once (it is rotated), and only the new access token is accepted.
class _ExpiredSessionApi implements HttpClientAdapter {
  _RefreshMode refreshMode = _RefreshMode.works;
  int refreshCalls = 0;

  /// Paths whose answer is held back until [release] is called for them.
  final Map<String, Completer<void>> _held = {};
  final List<({String path, String? auth})> seen = [];

  void hold(String path) => _held[path] = Completer<void>();
  void release(String path) => _held.remove(path)?.complete();

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final auth = options.headers['Authorization'] as String?;
    seen.add((path: options.path, auth: auth));
    if (options.path == ApiEndpoints.refreshToken) return _refresh(options);

    await _held[options.path]?.future;
    return auth == 'Bearer new-access' ? _json(200, {'data': options.path}) : _json(401, _errorBody('AUTH.TOKEN_EXPIRED'));
  }

  Future<ResponseBody> _refresh(RequestOptions options) async {
    refreshCalls++;
    // The API answers a moment later, so the other 401s arrive while this is still running.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (refreshMode == _RefreshMode.offline) {
      throw DioException.connectionError(requestOptions: options, reason: 'no network');
    }
    // While the server restarts, the hosting proxy has nowhere to send the request.
    if (refreshMode == _RefreshMode.serverRestarting) {
      return ResponseBody.fromString('404 page not found', 404);
    }
    final rotatedAway = refreshMode == _RefreshMode.rejected || refreshCalls > 1;
    return rotatedAway
        ? _json(401, _errorBody('User.RefreshTokenRevoked'))
        : _json(200, {
            'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
          });
  }

  static Map<String, Object?> _errorBody(String code) => {
        'data': null,
        'errors': [
          {'code': code, 'message': code}
        ],
      };

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

const _flags = '/api/v1/feature-flags/me';

/// One app session whose access token has run out.
class _Session {
  final storage = _FakeStorage();
  final api = _ExpiredSessionApi();
  int signedOut = 0;
  late final Dio dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = api;

  _Session() {
    dio.interceptors.add(AuthInterceptor(storage: storage, dio: dio, onAuthInvalidated: () async => signedOut++));
  }

  /// The request's answer, or the error it failed with.
  Future<Object> outcomeOf(String path) => dio.get(path).then<Object>((r) => r, onError: (Object e) => e);
}

void main() {
  group('reopening the app after the access token ran out', _sharedRefreshTests);
  group('when the refresh itself fails', _failedRefreshTests);
}

void _sharedRefreshTests() {
  test('two requests expire together: one refresh, both load, nobody is signed out', () async {
    final session = _Session();

    final responses = await Future.wait([session.dio.get(ApiEndpoints.profile), session.dio.get(_flags)]);

    expect(responses.map((r) => r.statusCode), [200, 200]);
    expect(session.api.refreshCalls, 1, reason: 'the refresh token is single-use; a second refresh would be rejected');
    expect(session.signedOut, 0);
    expect(session.storage.refreshToken, 'new-refresh');
  });

  test('a 401 that arrives after the refresh finished retries with the new token, without a second refresh', () async {
    final session = _Session();
    session.api.hold(_flags);
    final slow = session.dio.get(_flags);
    await session.dio.get(ApiEndpoints.profile);

    session.api.release(_flags);
    final response = await slow;

    expect(response.statusCode, 200);
    expect(session.api.refreshCalls, 1);
    expect(session.api.seen.last, (path: _flags, auth: 'Bearer new-access'));
    expect(session.signedOut, 0);
  });
}

void _failedRefreshTests() {
  test('refresh rejected: every waiting request fails and the user is signed out once', () async {
    final session = _Session()..api.refreshMode = _RefreshMode.rejected;

    final results = await Future.wait([session.outcomeOf(ApiEndpoints.profile), session.outcomeOf(_flags)]);

    expect(results, everyElement(isA<DioException>().having((e) => e.response?.statusCode, 'status', 401)));
    expect(session.signedOut, 1);
    expect(session.storage.clearTokensCalls, 1);
  });

  test('no network during the refresh: the login is kept and the caller sees a connection error', () async {
    final session = _Session()..api.refreshMode = _RefreshMode.offline;

    final result = await session.outcomeOf(ApiEndpoints.profile);

    expect(result, isA<DioException>().having((e) => e.type, 'type', DioExceptionType.connectionError));
    expect(session.signedOut, 0);
    expect(session.storage.refreshToken, 'old-refresh', reason: 'the next try can still refresh');
  });

  test('the server is restarting during the refresh: the login is kept for the next try', () async {
    final session = _Session()..api.refreshMode = _RefreshMode.serverRestarting;

    await session.outcomeOf(ApiEndpoints.profile);

    expect(session.signedOut, 0);
    expect(session.storage.refreshToken, 'old-refresh');
  });
}
