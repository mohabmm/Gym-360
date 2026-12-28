/// Runs a real app (its own `main`, router, providers and network code) against a real server,
/// inside `flutter test`, and lets a person drive it from outside: every POST to the control port
/// is one step ("tap احفظ", "type 0 a@b.c", "shot home"), answered with what went wrong, if anything.
///
/// Not part of the normal test run. From an app's folder:
///   flutter test --no-pub test_live/live_run.dart --dart-define=API_BASE_URL=http://127.0.0.1:8080
/// Environment: LIVE_PORT (control port), LIVE_SHOTS (folder for the pictures), LIVE_PHOTO (what the
/// gallery "picks").
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'live_steps.dart';
import 'phone_plugins.dart';

/// Real network, real clock.
class _LiveBinding extends LiveTestWidgetsFlutterBinding {
  @override
  bool get overrideHttpClient => false;
  @override
  bool get registerTestTextInput => true;
}

void runLiveApp(Future<void> Function() appMain) {
  _LiveBinding().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('live run', (tester) async {
    final home = Directory.systemTemp.createTempSync('live_app');
    installPhonePlugins(home);
    await _loadFonts();
    final steps = LiveSteps(tester, Directory(Platform.environment['LIVE_SHOTS'] ?? home.path));
    steps.phone(const Size(390, 844), 1);
    final report = FlutterError.onError;
    await appMain();
    FlutterError.onError = steps.note;
    PlatformDispatcher.instance.onError = steps.noteUncaught;
    await _serve(steps);
    FlutterError.onError = report;
  }, timeout: Timeout.none);
}

Future<void> _serve(LiveSteps steps) async {
  final server = await HttpServer.bind('127.0.0.1', int.parse(Platform.environment['LIVE_PORT'] ?? '9100'));
  debugPrint('LIVE READY ${server.port}');
  await for (final request in server) {
    final step = await utf8.decodeStream(request);
    final answer = await steps.run(step.trim());
    request.response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
    request.response.write(answer);
    await request.response.close();
    if (step.trim() == 'quit') break;
  }
  await server.close();
}

/// `flutter test` draws text as boxes; the fonts of the phone make it readable. The app's own
/// Google fonts are fetched by the app itself, as on a phone.
Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final fonts = '$root/bin/cache/artifacts/material_fonts';
  await _loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
  await _loadFont('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Medium.ttf', '$fonts/Roboto-Bold.ttf']);
}

Future<void> _loadFont(String family, List<String> files) {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(File(file).readAsBytes().then(ByteData.sublistView));
  }
  return loader.load();
}
