import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

import '../support/fake_audio_phone.dart';

/// Listening to a voice report: the member's (and the coach's) one button.
late FakeAudioPhone _phone;
late Directory _temp;

/// How many times the sound was fetched, and what each fetch brings.
late int _fetched;
late List<int> Function() _sound;

const _strings = VoiceNoteStrings(isArabic: true);
final _play = find.byKey(const Key('voice_note_play'));

SessionVoiceNote _note({String version = 'v1'}) => SessionVoiceNote.fromJson({
      'id': 'n1',
      'sessionId': 's1',
      'durationSeconds': 42,
      'transcriptStatus': 'Done',
      'createdAt': '2026-12-27T10:00:00Z',
      'audioVersion': version,
    });

Future<void> _open(WidgetTester tester, {String version = 'v1'}) => tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoiceNotePlayer(
          note: _note(version: version),
          strings: _strings,
          loadAudio: () async {
            _fetched++;
            return _sound();
          },
        ),
      ),
    ));

bool _saysItFailed() => find.text(_strings.loadFailed).evaluate().isNotEmpty;

/// Taps [target] and waits (real file work) until the phone starts or stops, or the failure is said.
Future<void> _tap(WidgetTester tester, Finder target) async {
  final wasPlaying = _phone.isPlaying;
  final hadFailed = _saysItFailed();
  bool answered() => _phone.isPlaying != wasPlaying || (!hadFailed && _saysItFailed());
  await tester.runAsync(() => tester.tap(target));
  for (var i = 0; i < 200 && !answered(); i++) {
    await _aMoment(tester);
  }
  for (var i = 0; i < 5; i++) {
    await _aMoment(tester);
  }
}

Future<void> _aMoment(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump(const Duration(milliseconds: 20));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() {
    JustAudioPlatform.instance = _phone = FakeAudioPhone();
    _temp = Directory.systemTemp.createTempSync('voice_player');
    _fetched = 0;
    _sound = () => 'whole'.codeUnits;
    _phone.isBroken = (path) => File(path).readAsStringSync() != 'whole';
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => _temp.path);
  });
  tearDown(() => _temp.deleteSync(recursive: true));

  testWidgets('one tap fetches and plays, the next pauses, and it is fetched only once', (tester) async {
    await _open(tester);
    expect(find.text('0:42'), findsOneWidget);
    expect(_fetched, 0, reason: 'nothing is downloaded before the member asks');

    await _tap(tester, _play);
    expect(_phone.isPlaying, isTrue);
    expect(find.byIcon(Icons.pause), findsOneWidget);

    await _tap(tester, _play);
    expect(_phone.isPlaying, isFalse);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await _tap(tester, _play);
    expect((_phone.isPlaying, _fetched), (true, 1));
    await _close(tester);
  });

  testWidgets('at its end it goes back to the start, ready to be heard again', (tester) async {
    await _open(tester);
    await _tap(tester, _play);

    _phone.finish();
    for (var i = 0; i < 10; i++) {
      await _aMoment(tester);
    }

    expect((_phone.isPlaying, _phone.position), (false, Duration.zero));
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    await _close(tester);
  });

  testWidgets('no network: it says so, and "try again" plays it', (tester) async {
    _sound = () => throw const ApiException(message: 'down', statusCode: 503, errorCode: 'DOWN');
    await _open(tester);
    await _tap(tester, _play);
    expect(_phone.isPlaying, isFalse);
    expect(find.text(_strings.loadFailed), findsOneWidget);
    expect(find.textContaining('503'), findsNothing);

    _sound = () => 'whole'.codeUnits;
    await _tap(tester, find.text(_strings.retry));
    expect(_phone.isPlaying, isTrue);
    expect(find.text(_strings.loadFailed), findsNothing);
    await _close(tester);
  });

  // The app was closed in the middle of saving it: the half file stayed, and was opened for ever.
  testWidgets('a recording saved only in part is fetched again on "try again"', (tester) async {
    File('${_temp.path}/voice_s1_v1.m4a').writeAsStringSync('who');
    await _open(tester);
    await _tap(tester, _play);
    expect((_phone.isPlaying, _fetched), (false, 0));

    await _tap(tester, find.text(_strings.retry));
    expect((_phone.isPlaying, _fetched), (true, 1));
    await _close(tester);
  });

  testWidgets('when the coach records again, the new recording is the one played', (tester) async {
    await _open(tester);
    await _tap(tester, _play);
    await tester.runAsync(() async {
      await _open(tester, version: 'v2');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 50));

    await _tap(tester, _play);
    expect(_fetched, 2);
    expect(File('${_temp.path}/voice_s1_v2.m4a').existsSync(), isTrue);
    await _close(tester);
  });
}
