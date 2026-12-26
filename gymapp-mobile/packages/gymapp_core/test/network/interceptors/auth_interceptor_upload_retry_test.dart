import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// A coach records a voice report (or a member adds a progress photo) after the 60-minute
/// access token ran out: the upload comes back 401, the session is renewed, and the same
/// upload has to go out again.

class _FakeStorage extends SecureStorageService {
  String? accessToken = 'old-access';
  String? refreshToken = 'old-refresh';

  @override
  Future<String?> getAccessToken() async => accessToken;

  @override
  Future<String?> getRefreshToken() async => refreshToken;

  @override
  Future<String?> getCurrentGymId() async => 'gym-1';

  @override
  Future<void> saveTokens({required AccessToken accessToken, required RefreshToken refreshToken}) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }
}

/// Accepts only the new access token and keeps the body of every upload it was sent.
class _UploadApi implements HttpClientAdapter {
  final List<({String? auth, String body})> uploads = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (options.path == ApiEndpoints.refreshToken) {
      return _json(200, {
        'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
      });
    }
    final auth = options.headers['Authorization'] as String?;
    final bytes = await requestStream!.expand((chunk) => chunk).toList();
    uploads.add((auth: auth, body: latin1.decode(bytes)));
    return auth == 'Bearer new-access' ? _json(200, {'data': 'note-1'}) : _json(401, {'data': null, 'errors': <Object?>[]});
  }

  static ResponseBody _json(int status, Object body) => ResponseBody.fromString(jsonEncode(body), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  test('an upload that hits an expired token is sent again whole after the session is renewed', () async {
    final api = _UploadApi();
    final client = ApiClient(baseUrl: 'https://api.test', storage: _FakeStorage(), enableLogging: false);
    client.dio.httpClientAdapter = api;
    final form = FormData.fromMap({
      'durationSeconds': 42,
      'file': MultipartFile.fromBytes(utf8.encode('voice-report-audio'), filename: 'report.m4a'),
    });

    final id = await client.upload<String>(
      '/scheduling/sessions/s1/voice-note',
      formData: form,
      parser: (data) => data as String,
    );

    expect(id, 'note-1');
    expect(api.uploads.map((u) => u.auth), ['Bearer old-access', 'Bearer new-access']);
    final retried = api.uploads.last.body;
    expect(retried, api.uploads.first.body, reason: 'same fields, same file, same boundary');
    expect(retried, allOf(contains('voice-report-audio'), contains('report.m4a'), contains('42')));
  });
}
