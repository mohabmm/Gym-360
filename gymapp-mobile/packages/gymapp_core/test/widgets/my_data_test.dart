import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

/// Answers with [status] and the person's data.
class _Server implements HttpClientAdapter {
  final int status;

  _Server(this.status);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async =>
      ResponseBody.fromString(
        jsonEncode({'data': status == 200 ? {'name': 'Mona'} : null}),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

class _Storage extends SecureStorageService {
  @override
  Future<String?> read(SecureStorageKey key) async => null;
}

/// The phone's share sheet.
class _ShareSheet extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

/// Taps "Download my data" in the desk app's settings.
Future<_ShareSheet> _askForMyData(WidgetTester tester, {required int serverAnswers}) async {
  final sheet = _ShareSheet();
  SharePlatform.instance = sheet;
  final api = ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false);
  api.dio.httpClientAdapter = _Server(serverAnswers);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: PdplSettingsSection(apiClient: api))));

  await tester.tap(find.text('Download my data'));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(seconds: 1));
  return sheet;
}

void main() {
  // It used to be written into the app's own folder, where nobody can find it.
  testWidgets('the copy of my data opens the share sheet, to save or send it', (tester) async {
    final sheet = await _askForMyData(tester, serverAnswers: 200);

    final file = sheet.shared.single.files!.single;
    expect(utf8.decode(await file.readAsBytes()), contains('"name": "Mona"'));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('when the server cannot make it, the person is told and stays on the page', (tester) async {
    final sheet = await _askForMyData(tester, serverAnswers: 500);

    expect(sheet.shared, isEmpty);
    expect(find.textContaining("couldn't prepare your data"), findsOneWidget);
    expect(find.byType(PdplSettingsSection), findsOneWidget);
  });
}
