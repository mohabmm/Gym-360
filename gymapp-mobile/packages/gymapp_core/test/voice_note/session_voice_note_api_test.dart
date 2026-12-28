import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

class _Storage extends SecureStorageService {
  @override
  Future<String?> read(SecureStorageKey key) async => null;
}

/// The server's answer about one session's voice report.
class _Server implements HttpClientAdapter {
  int status = 200;
  Object? body;
  final asked = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancelled) async {
    asked.add(options);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

const _session = SessionId('s1');

Map<String, dynamic> _report({String status = 'Done', String type = 'audio/mp4'}) => {
      'id': 'v1',
      'sessionId': 's1',
      'memberId': 'm1',
      'durationSeconds': 42,
      'contentType': type,
      'transcript': 'سكوات 3 في 10',
      'transcriptStatus': status,
      'transcriptEdited': true,
      'createdAt': '2026-12-20T10:00:00Z',
      'updatedAt': '2026-12-20T11:00:00Z',
    };

void main() {
  late _Server server;
  late SessionVoiceNoteApi reports;

  setUp(() {
    server = _Server()..body = {'data': _report()};
    reports = SessionVoiceNoteApi(
      ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false)
        ..dio.httpClientAdapter = server,
    );
  });

  test('a session whose coach recorded nothing has no report, which is not an error', () async {
    server
      ..status = 404
      ..body = {'errors': <Object>[]};

    expect(await reports.get(_session), isNull);
  });

  test('a report that could not be loaded is an error, never "nothing recorded"', () async {
    server
      ..status = 500
      ..body = {'errors': <Object>[]};

    await expectLater(reports.get(_session), throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)));
  });

  test('the report arrives with whose it is, how long it is and its text', () async {
    final report = (await reports.get(_session))!;

    expect((report.id, report.sessionId, report.memberId), ('v1', 's1', 'm1'));
    expect((report.durationSeconds, report.transcript, report.transcriptEdited), (42, 'سكوات 3 في 10', true));
    expect(report.status, VoiceTranscriptStatus.done);
  });

  test('where the text stands is told apart, and an unknown answer means still being written', () {
    expect([
      for (final status in ['Done', 'Failed', 'NotConfigured', 'Pending', 'Later'])
        SessionVoiceNote.fromJson(_report(status: status)).status,
    ], [
      VoiceTranscriptStatus.done,
      VoiceTranscriptStatus.failed,
      VoiceTranscriptStatus.notConfigured,
      VoiceTranscriptStatus.pending,
      VoiceTranscriptStatus.pending,
    ]);
  });

  test('a recording is kept under the ending of its own kind, so the phone can open it', () {
    expect([
      for (final type in ['audio/ogg', 'audio/webm', 'audio/wav', 'audio/mpeg', 'audio/aac', 'audio/mp4'])
        SessionVoiceNote.fromJson(_report(type: type)).fileExtension,
    ], ['ogg', 'webm', 'wav', 'mp3', 'aac', 'm4a']);
  });

  test('the recording is sent as a file with its length in seconds', () async {
    await reports.uploadBytes(_session, bytes: [1, 2, 3], fileName: 'report.webm', durationSeconds: 42);

    final sent = server.asked.single.data as FormData;
    expect({for (final field in sent.fields) field.key: field.value}, {'durationSeconds': '42'});
    expect((sent.files.single.key, sent.files.single.value.filename, sent.files.single.value.length),
        ('file', 'report.webm', 3));
  });

  test('the corrected text is what the coach typed', () async {
    await reports.updateTranscript(_session, 'سكوات 4 في 10');

    expect([server.asked.single.method, server.asked.single.data], ['PUT', {'transcript': 'سكوات 4 في 10'}]);
  });

  test('the small line under a failure says the server\'s status and code, never more', () {
    expect(voiceNoteErrorDetail(const ApiException(message: 'x', statusCode: 503, errorCode: 'Speech.Down')),
        '503 · Speech.Down');
    expect(voiceNoteErrorDetail(const ApiException(message: 'x', statusCode: 500)), '500');
    expect(voiceNoteErrorDetail(StateError('secret words')), 'StateError');
  });
}
