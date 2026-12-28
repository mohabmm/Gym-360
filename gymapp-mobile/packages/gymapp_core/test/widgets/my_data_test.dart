import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

/// Answers with [status] and the person's data.
class _Server implements HttpClientAdapter {
  final int status;
  final asked = <String>[];

  _Server(this.status);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancelled) async {
    asked.add('${options.method} ${options.path}');
    if (status == 0) throw DioException.connectionError(requestOptions: options, reason: 'https://api.test refused');
    return ResponseBody.fromString(
      jsonEncode({'data': status == 200 ? {'name': 'Mona'} : null}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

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

/// Opens "Delete my account" and types [word]. Returns the server and how often the app was told to sign out.
Future<(_Server, List<void>)> _deleteMyAccount(WidgetTester tester,
    {required int serverAnswers, String locale = 'en', String? word}) async {
  final server = _Server(serverAnswers);
  final signedOut = <void>[];
  final api = ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false)..dio.httpClientAdapter = server;
  final arabic = locale == 'ar';
  await tester.pumpWidget(MaterialApp(
    locale: Locale(locale),
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: PdplSettingsSection(apiClient: api, onAfterDeletion: () async => signedOut.add(null))),
  ));
  await tester.tap(find.text(arabic ? 'حذف الحساب' : 'Delete my account'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), word ?? (arabic ? 'حذف' : 'delete '));
  await tester.pump();
  await tester.tap(find.text(arabic ? 'حذف نهائيا' : 'Delete forever'));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
  return (server, signedOut);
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

  group('deleting my account', () {
    // It said every record is erased within 30 days, and nothing does that.
    for (final (locale, button, closes) in [
      ('ar', 'حذف الحساب', 'حسابك هيتقفل دلوقتي ومش هينفع ترجعه'),
      ('en', 'Delete my account', 'Your account closes now and cannot be opened again'),
    ]) {
      testWidgets('says what really happens to the account and the old data ($locale)', (tester) async {
        await tester.pumpWidget(MaterialApp(
          locale: Locale(locale),
          supportedLocales: const [Locale('en'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(body: PdplSettingsSection(apiClient: ApiClient(baseUrl: 'https://api.test', storage: _Storage(), enableLogging: false))),
        ));
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(find.textContaining(closes), findsOneWidget);
        expect(find.textContaining('30'), findsNothing);
      });
    }

    testWidgets('goes to the server once the word is typed, says so and signs out', (tester) async {
      final (server, signedOut) = await _deleteMyAccount(tester, serverAnswers: 204);

      expect(server.asked, ['DELETE ${ApiEndpoints.deleteAccount}']);
      expect(signedOut, hasLength(1));
      expect(find.text('Your account has been deleted.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('an Arabic keyboard is enough to confirm', (tester) async {
      final (server, _) = await _deleteMyAccount(tester, serverAnswers: 204, locale: 'ar');

      expect(server.asked, hasLength(1));
      expect(find.text('تم حذف حسابك.'), findsOneWidget);
    });

    testWidgets('any other word deletes nothing', (tester) async {
      final (server, signedOut) = await _deleteMyAccount(tester, serverAnswers: 204, word: 'delet');

      expect(server.asked, isEmpty);
      expect(signedOut, isEmpty);
    });

    // The page showed the raw error of the network library, address and all.
    for (final (status, says) in [(500, "wasn't deleted"), (0, 'Could not reach the server')]) {
      testWidgets('answered $status, the person reads why and is not signed out', (tester) async {
        final (_, signedOut) = await _deleteMyAccount(tester, serverAnswers: status);

        expect(find.textContaining(says), findsOneWidget);
        expect(find.textContaining('Exception'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(PdplSettingsSection), findsOneWidget);
        expect(signedOut, isEmpty);
      });
    }
  });
}
