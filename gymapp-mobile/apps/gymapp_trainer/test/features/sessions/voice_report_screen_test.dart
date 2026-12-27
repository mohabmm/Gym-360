import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/voice_note/session_voice_note_screen.dart';
import 'package:record/record.dart';

import '../../integration/helpers/coach_page.dart';
import '../../integration/helpers/fake_microphone.dart';
import '../../integration/helpers/recorded_request.dart';
import '../../integration/helpers/test_api_client.dart';

/// The coach's voice report on a session: record, send, and what they see while the server turns
/// it into text.
const _session = SessionId('s1');
final _note = ApiEndpoints.sessionVoiceNote(_session);

/// The page the coach opens the report from.
class _Session extends StatelessWidget {
  const _Session();

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const SessionVoiceNoteScreen(sessionId: 's1'))),
        child: const Text('the session'),
      );
}

late TestApiClient t;
late FakeMicrophone _mic;
late Directory _temp;

Map<String, dynamic> _report(String status, {String? text}) => {
      'id': 'note-1',
      'sessionId': 's1',
      'durationSeconds': 42,
      'transcript': text,
      'transcriptStatus': status,
      'createdAt': '2026-12-27T18:00:00Z',
      'audioVersion': 'v1',
    };

void _serverHas(Map<String, dynamic>? Function() report) => t.adapter.onGet(_note, respond: (_) {
      final now = report();
      return now == null ? t.adapter.error(404, code: 'NOT_FOUND') : t.adapter.ok(now);
    });

/// How many times the report was asked for.
int get _asked => t.sent('GET', _note).length;

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      isFeatureEnabledProvider.overrideWith((ref, flag) => true),
    ],
    child: const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _Session(),
    ),
  ));
  await tapAndSettle(tester, find.text('the session'));
}

/// Starts recording, and lets [seconds] pass.
Future<void> _recordFor(WidgetTester tester, int seconds) async {
  await tester.tap(find.byKey(const Key('voice_note_start')));
  await tester.pump();
  for (var i = 0; i < seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

/// Stops and waits for the file to be read and sent (real file reading, so real time).
Future<void> _stopAndSend(WidgetTester tester) async {
  File(_mic.path!).writeAsStringSync('the sound');
  await _tapAndSend(tester, find.byKey(const Key('voice_note_stop')));
}

Future<void> _tapAndSend(WidgetTester tester, Finder button) async {
  await tester.runAsync(() async {
    await tester.tap(button);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pumpAndSettle();
}

/// A test that leaves the page at its end, in time for the recorder (one per app) to be let go.
void _testReport(String what, Future<void> Function(WidgetTester) body) => testWidgets(what, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump();
      }
    });

void main() {
  setUp(() {
    t = buildTestApiClient();
    _temp = Directory.systemTemp.createTempSync('voice_report');
    RecordPlatform.instance = _mic = FakeMicrophone();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => _temp.path);
  });
  tearDown(() => _temp.deleteSync(recursive: true));
  _recordingTests();
  _recordingEdgeTests();
  _textTests();
}

void _recordingTests() {
  _testReport('a recorded report is sent with its length, and the coach is told the client has it', (tester) async {
    var sent = false;
    _serverHas(() => sent ? _report('Done', text: 'عملنا بنش') : null);
    t.adapter.onPost(_note, respond: (_) {
      sent = true;
      return t.adapter.ok(_report('Done', text: 'عملنا بنش'));
    });
    await _open(tester);

    await _recordFor(tester, 3);
    expect(find.text('0:03'), findsOneWidget);
    await _stopAndSend(tester);

    expect(t.sent('POST', _note), hasLength(1));
    expect(t.requestWhere(method: 'POST').body.toString(), matches(RegExp(r'name="durationSeconds"\s+3\s')));
    expect(find.text('اتبعت للمتدرب'), findsOneWidget);
    expect(find.text('عملنا بنش'), findsOneWidget);
  });

  _testReport('a report that was not sent says so, and never that the client has it', (tester) async {
    _serverHas(() => null);
    t.adapter.onPost(_note, respond: (_) => t.adapter.error(500));
    await _open(tester);

    await _recordFor(tester, 1);
    await _stopAndSend(tester);

    expect(find.text('التسجيل ماتبعتش، جرب تاني'), findsOneWidget);
    expect(find.text('اتبعت للمتدرب'), findsNothing);
    expect(find.byKey(const Key('voice_note_start')), findsOneWidget, reason: 'the coach can record again');
  });

  // The gym's Wi-Fi drops and the coach had to say the whole report again: it was deleted.
  _testReport('a report that was not sent is kept, and goes with one tap when the network is back', (tester) async {
    var online = false;
    _serverHas(() => online ? _report('Done', text: 'عملنا بنش') : null);
    t.adapter.onPost(_note, respond: (_) => online ? t.adapter.ok(_report('Done', text: 'عملنا بنش')) : t.adapter.error(500));
    await _open(tester);
    await _recordFor(tester, 3);
    await _stopAndSend(tester);
    final recording = File(_mic.path!);
    expect(recording.existsSync(), isTrue);

    online = true;
    await _tapAndSend(tester, find.byKey(const Key('voice_note_send_again')));

    expect(t.sent('POST', _note), hasLength(2));
    final again = t.adapter.recorded.lastWhere((r) => r.method == 'POST').body.toString();
    expect(again, matches(RegExp(r'name="durationSeconds"\s+3\s')));
    expect(find.text('اتبعت للمتدرب'), findsOneWidget);
    expect(find.byKey(const Key('voice_note_send_again')), findsNothing);
    expect(recording.existsSync(), isFalse, reason: 'once sent, nothing stays on the phone');
  });

  _testReport('a new recording takes the place of the one that was not sent', (tester) async {
    _serverHas(() => null);
    t.adapter.onPost(_note, respond: (_) => t.adapter.error(500));
    await _open(tester);
    await _recordFor(tester, 1);
    await _stopAndSend(tester);
    final first = File(_mic.path!);

    await tester.runAsync(() async {
      await _recordFor(tester, 1);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    expect(first.existsSync(), isFalse);
    expect(find.byKey(const Key('voice_note_send_again')), findsNothing);
  });

  _testReport('a cancelled recording is not sent', (tester) async {
    _serverHas(() => null);
    await _open(tester);

    await _recordFor(tester, 1);
    await tapAndSettle(tester, find.text('إلغاء'));

    expect(t.sent('POST', _note), hasLength(0));
    expect(find.byKey(const Key('voice_note_start')), findsOneWidget);
  });

  _testReport('without the microphone permission nothing is recorded and the coach is told why', (tester) async {
    _mic.allowed = false;
    _serverHas(() => null);
    await _open(tester);

    await _recordFor(tester, 1);

    expect(find.byKey(const Key('voice_note_error')), findsOneWidget);
    expect(find.byKey(const Key('voice_note_stop')), findsNothing);
    expect(_mic.path, isNull);
  });
}

void _recordingEdgeTests() {
  _testReport('a report stops and sends itself at ten minutes, the most the server takes', (tester) async {
    _serverHas(() => null);
    t.adapter.onPost(_note, respond: (_) => t.adapter.ok(_report('Pending')));
    await _open(tester);
    await _recordFor(tester, 599);
    expect(find.text('9:59'), findsOneWidget);
    File(_mic.path!).writeAsStringSync('the sound');

    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 60 && find.text('اتبعت للمتدرب').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 10));
    }

    expect(t.requestWhere(method: 'POST').body.toString(), matches(RegExp(r'name="durationSeconds"\s+600\s')));
    expect(find.byKey(const Key('voice_note_stop')), findsNothing);
    // Past the request's own time limits, which run on the test's clock here.
    await tester.pump(const Duration(minutes: 5));
  });

  _testReport('two quick taps record once, and a second is counted once', (tester) async {
    _serverHas(() => null);
    await _open(tester);
    final start = tester.getCenter(find.byKey(const Key('voice_note_start')));
    await tester.tapAt(start);
    await tester.tapAt(start);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(_mic.starts, 1);
    expect(find.text('0:04'), findsOneWidget);
  });

  _testReport('a microphone another app is using: the coach is told, and can try again', (tester) async {
    _mic.taken = true;
    _serverHas(() => null);
    await _open(tester);
    await _recordFor(tester, 1);
    expect(find.text('المايك ماشتغلش. اقفل أي تطبيق تاني بيستخدمه وجرب تاني.'), findsOneWidget);

    _mic.taken = false;
    await _recordFor(tester, 1);
    expect(find.byKey(const Key('voice_note_stop')), findsOneWidget);
  });

  _testReport('going back in the middle of a recording asks first', (tester) async {
    _serverHas(() => null);
    await _open(tester);
    await _recordFor(tester, 2);
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('التسجيل ده لسه ماتبعتش للمتدرب.'), findsOneWidget);

    await tester.tap(find.text('كمل كتابة'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('voice_note_stop')), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('اخرج'));
    await tester.pumpAndSettle();
    expect(find.text('the session'), findsOneWidget);
  });

  // If the network drops after the coach left, nobody tells them and the recording is out of reach.
  _testReport('going back while the report is still being sent asks first', (tester) async {
    _serverHas(() => null);
    await _open(tester);
    await _recordFor(tester, 2);
    File(_mic.path!).writeAsStringSync('the sound');
    await tester.tap(find.byKey(const Key('voice_note_stop')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(t.sent('POST', _note), isEmpty, reason: 'still on its way');
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('التسجيل ده لسه ماتبعتش للمتدرب.'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    // Past the request's own time limits, which run on the test's clock here.
    await tester.pump(const Duration(minutes: 5));
  });
}

void _textTests() {
  _testReport('while the text is on its way the page looks again by itself, and stops once it is there', (tester) async {
    var ready = false;
    _serverHas(() => ready ? _report('Done', text: 'عملنا سكوات') : _report('Pending'));
    await _open(tester);
    expect(find.text('عملنا سكوات'), findsNothing);

    ready = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('عملنا سكوات'), findsOneWidget);

    final asked = _asked;
    await tester.pump(const Duration(seconds: 30));
    expect(_asked, asked);
  });

  _testReport('a report that could not become text can be tried again', (tester) async {
    var status = 'Failed';
    _serverHas(() => _report(status, text: status == 'Done' ? 'عملنا سكوات' : null));
    t.adapter.onPost(ApiEndpoints.sessionVoiceNoteTranscribe(_session), respond: (_) {
      status = 'Done';
      return t.adapter.ok(_report(status));
    });
    await _open(tester);
    expect(find.byKey(const Key('voice_note_to_exercises')), findsNothing, reason: 'there is no text to read exercises from');

    await tapAndSettle(tester, find.byKey(const Key('voice_note_transcribe_again')));

    expect(find.text('عملنا سكوات'), findsOneWidget);
    expect(find.byKey(const Key('voice_note_to_exercises')), findsOneWidget);
  });

  _testReport("the coach's correction of the text is what is saved and shown", (tester) async {
    var text = 'عملنا سكواد';
    _serverHas(() => _report('Done', text: text));
    t.adapter.onPut(ApiEndpoints.sessionVoiceNoteTranscript(_session), respond: (RecordedRequest r) {
      text = r.bodyAsMap!['transcript'] as String;
      return t.adapter.ok(_report('Done', text: text));
    });
    await _open(tester);

    await tapAndSettle(tester, find.byKey(const Key('voice_note_edit_text')));
    await tester.enterText(find.byKey(const Key('voice_note_text_field')), 'عملنا سكوات');
    await tapAndSettle(tester, find.byKey(const Key('voice_note_save_text')));

    expect(find.text('عملنا سكوات'), findsOneWidget);
    expect(find.text('اتحفظ'), findsOneWidget);
  });
}
