import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The login kept on this phone.
class _Phone extends SecureStorageService {
  String access = 'old-access';
  String refresh = 'old-refresh';

  @override
  Future<String?> getAccessToken() async => access;

  @override
  Future<String?> getRefreshToken() async => refresh;

  @override
  Future<String?> getCurrentGymId() async => null;

  @override
  Future<void> saveTokens({required AccessToken accessToken, required RefreshToken refreshToken}) async {
    access = accessToken;
    refresh = refreshToken;
  }
}

/// The server: "old-access" has run out when [hourPassed]; the password is "first-pass1" at first.
class _Server implements HttpClientAdapter {
  final bool hourPassed;
  String password = 'first-pass1';

  /// The net drops after the next change is done, before its answer arrives.
  bool answerIsLost = false;
  final List<(String, Object?)> asked = [];

  _Server({this.hourPassed = false});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? _, Future<void>? __) async {
    asked.add((options.path, options.data));
    if (options.path == ApiEndpoints.refreshToken) {
      return _answer(200, {'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'}});
    }
    if (hourPassed && options.headers['Authorization'] == 'Bearer old-access') return _refusal('AUTH.TOKEN_EXPIRED');
    final body = options.data as Map;
    if (body['currentPassword'] != password) return _refusal('User.InvalidCredentials');
    if (body['newPassword'] == password) return _refusal('User.PasswordNotChanged', status: 400);
    password = body['newPassword'] as String;
    if (!answerIsLost) return _answer(200, {'data': null});
    answerIsLost = false;
    throw DioException.connectionError(requestOptions: options, reason: 'the net dropped');
  }

  ResponseBody _refusal(String code, {int status = 401}) => _answer(status, {'data': null, 'errors': [{'code': code, 'message': code}]});

  ResponseBody _answer(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Phone phone;
  late int signedOut;

  setUp(() {
    phone = _Phone();
    signedOut = 0;
  });

  ApiClient appOver(_Server server) {
    final api = ApiClient(
      baseUrl: 'https://api.test',
      storage: phone,
      enableLogging: false,
      onAuthInvalidated: () async => signedOut++,
    );
    api.dio.httpClientAdapter = server;
    return api;
  }

  Future<void> change(_Server server, {String current = 'first-pass1'}) =>
      appOver(server).changePassword(PasswordChange(current: current, next: 'mine-now-9'));

  test('says which login is this phone\'s, so only the other phones are signed out', () async {
    final server = _Server();

    await change(server);

    final (path, body) = server.asked.single;
    expect(path, ApiEndpoints.changePassword);
    expect(body, {'currentPassword': 'first-pass1', 'newPassword': 'mine-now-9', 'refreshToken': 'old-refresh'});
  });

  test('after an hour with the app open the renewed login is the one kept, not the used-up one', () async {
    final server = _Server(hourPassed: true);

    await change(server);

    expect((server.asked.last.$2! as Map)['refreshToken'], 'new-refresh');
    expect(phone.refresh, 'new-refresh');
  });

  test('a wrong current password is told at once and signs nobody out', () async {
    final server = _Server();

    await expectLater(
      change(server, current: 'not-mine1'),
      throwsA(isA<ApiException>().having((e) => e.errorCode, 'code', 'User.InvalidCredentials')),
    );

    expect(server.asked, hasLength(1), reason: 'the login is fine: nothing to renew');
    expect(signedOut, 0);
  });

  // The password was changed, the app said it was not, and then that the old one was wrong.
  for (final again in ['mine-now-9', 'another-one-7']) {
    test('when the net drops before the answer, saving again with "$again" ends with that password', () async {
      final server = _Server()..answerIsLost = true;
      final app = appOver(server);
      final first = app.changePassword(const PasswordChange(current: 'first-pass1', next: 'mine-now-9'));
      await expectLater(first, throwsA(isA<ApiException>()));

      await app.changePassword(PasswordChange(current: 'first-pass1', next: again));

      expect(server.password, again);
    });
  }
}
