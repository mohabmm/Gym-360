import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A 401 that belongs to no current session: the request left without a token, or with the
/// token of a session that has ended since, and its answer comes back just as a new login is
/// saving its tokens. It used to wipe those new tokens and sign the person out again.

class _FakeStorage extends SecureStorageService {
  String? accessToken;
  String? refreshToken;
  int clearTokensCalls = 0;

  /// Runs once, right after the interceptor looked for a refresh token: the moment the new
  /// login lands in the race.
  void Function()? afterRefreshTokenRead;

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async {
    final found = refreshToken;
    afterRefreshTokenRead?.call();
    afterRefreshTokenRead = null;
    return found;
  }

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

/// Answers 401; [whileInFlight] runs when the request has left and before its answer is back.
class _RejectingApi implements HttpClientAdapter {
  final void Function() whileInFlight;

  _RejectingApi(this.whileInFlight);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    whileInFlight();
    return ResponseBody.fromString(jsonEncode({'data': null, 'errors': <Object?>[]}), 401, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

/// Refuses the old login and renews it, but the person signs out before the renewal is back.
class _SlowRenewal implements HttpClientAdapter {
  final void Function() beforeTheAnswer;

  _SlowRenewal(this.beforeTheAnswer);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final renewing = options.path == ApiEndpoints.refreshToken;
    if (renewing) beforeTheAnswer();
    final body = renewing ? {'data': {'accessToken': 'renewed-access', 'refreshToken': 'renewed-refresh'}} : {'data': null};
    return ResponseBody.fromString(jsonEncode(body), renewing ? 200 : 401, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  // Every sign-out asks the server something first; on slow wifi its renewal came back after the
  // phone was handed over and opened the app as the person who had just left.
  for (final next in const [null, 'next-person']) {
    test('a renewal that lands after the sign-out does not bring the login back (then: $next)', () async {
      final storage = _FakeStorage()
        ..accessToken = 'old-access'
        ..refreshToken = 'old-refresh';
      final api = _SlowRenewal(() => storage
        ..accessToken = next
        ..refreshToken = next);
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = api;
      dio.interceptors.add(AuthInterceptor(storage: storage, dio: dio, onAuthInvalidated: () async {}));

      await expectLater(dio.delete(ApiEndpoints.deviceTokens), throwsA(isA<DioException>()));

      expect((storage.accessToken, storage.refreshToken), (next, next));
    });
  }

  const carriedTokens = {'no token': null, 'the token of a session that ended since': 'old-access'};

  for (final MapEntry(key: what, value: carried) in carriedTokens.entries) {
    test('a 401 for a request sent with $what does not wipe the login that just landed', () async {
      final storage = _FakeStorage()..accessToken = carried;
      var signedOut = 0;
      // The person signs out while the request is on its way…
      final api = _RejectingApi(() => storage.accessToken = null);
      // …and signs in again just as its 401 is being handled.
      storage.afterRefreshTokenRead = () => storage
        ..accessToken = 'fresh-access'
        ..refreshToken = 'fresh-refresh';
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = api;
      dio.interceptors.add(AuthInterceptor(storage: storage, dio: dio, onAuthInvalidated: () async => signedOut++));

      await expectLater(
        dio.get(ApiEndpoints.profile),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 401)),
      );

      expect(storage.accessToken, 'fresh-access');
      expect(storage.refreshToken, 'fresh-refresh');
      expect(storage.clearTokensCalls, 0);
      expect(signedOut, 0);
    });
  }
}
