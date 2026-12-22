import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/exercise_matcher.dart';
import 'package:gymapp_trainer/features/sessions/domain/voice_report/report_exercises.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_draft.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_providers.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/report_exercises/report_exercises_screen.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/voice_note/session_voice_note_screen.dart';

import '../features/sessions/exercise_library_fixture.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    loader.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
  }
  await loader.load();
}

String _find(String name) => Directory('/usr/share/fonts').listSync(recursive: true).map((f) => f.path).firstWhere((p) => p.endsWith(name));

Future<void> _shot(WidgetTester tester, String name, Widget home, List<Override> overrides, double height) async {
  tester.view.physicalSize = Size(390 * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [isFeatureEnabledProvider.overrideWith((ref, f) => true), ...overrides],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: AppColors.primary, fontFamily: 'Shot', fontFamilyFallback: const ['ShotAr']),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$name.png'));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
    await _font('ShotAr', [_find('NotoSansArabic-Regular.ttf'), _find('NotoSansArabic-Bold.ttf')]);
    await _font('Shot', [_find('NotoSans-Regular.ttf'), _find('NotoSans-Bold.ttf')]);
    final root = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
    await _font('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  ReportReview review(String text, [List<ExerciseRowDraft> saved = const []]) => ReportReview(
      clientId: 'c1', read: ReportExercises.read(text, ExerciseMatcher(seededLibrary)), saved: saved, library: seededLibrary);

  const real = 'بنش بريس، 3 في 10 لات بول داون، 3 في 20 دونبل باي سيفس، 3 في 10.';

  testWidgets('voice', (tester) => _shot(tester, '1-voice', const SessionVoiceNoteScreen(sessionId: 's1'), [
        coachSessionVoiceNoteProvider('s1').overrideWith((ref) async => SessionVoiceNote(
            id: 'n', sessionId: SessionId('s1'), durationSeconds: 12, contentType: 'audio/mp4', transcript: real,
            status: VoiceTranscriptStatus.done, transcriptEdited: false, createdAt: DateTime(2026, 12, 16))),
      ], 620));

  testWidgets('review', (tester) => _shot(tester, '2-review', const ReportExercisesScreen(sessionId: 's1'), [
        reportReviewProvider('s1').overrideWith((ref) async => review(real)),
      ], 844));

  testWidgets('fix', (tester) => _shot(tester, '3-fix', const ReportExercisesScreen(sessionId: 's1'), [
        reportReviewProvider('s1').overrideWith((ref) async => review(
              'زحليقة الفيل 3 في 10، المرة الجاية نزود الوزن 5 كيلو',
              [ExerciseRowDraft.fromReps(name: 'Leg Press', count: 1, reps: '12', weight: 100)],
            )),
      ], 1750));
}
