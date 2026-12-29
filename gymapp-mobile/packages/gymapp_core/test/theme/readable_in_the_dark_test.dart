import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../exercise_progress/board_fixtures.dart';
import '../support/readable.dart';

/// On a phone set to the dark look the coach's "next session" line was dark grey on grey, and the
/// muscle names were empty pills.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final json = trialBoardJson(paid: true);
  for (final exercise in json['exercises'] as List) {
    (exercise as Map)['muscleGroups'] = ['Chest', 'Triceps'];
  }
  final board = ExerciseProgressModel.fromJson(json);
  const strings = ExerciseProgressStrings(true);
  final note = SessionVoiceNote.fromJson(const {
    'sessionId': 's3',
    'durationSeconds': 20,
    'id': 'v1',
    'createdAt': '2026-11-08T18:30:00Z',
    'transcript': 'شغل حلو النهارده',
  });

  final pages = <String, Widget>{
    'the recap of a session': SessionRecapView(
        board: board, session: board.sessions.last, strings: strings, coachName: 'كريم', forMember: true),
    'the list of sessions': SessionFeed(
        board: board, month: const ProgressMonth(2026, 11), strings: strings, onOpenSession: (_) {}, now: DateTime(2026, 11, 30)),
    'the month in colours': ConsistencyHeatmap(
        heatmap: HeatmapMonth.of(board, const ProgressMonth(2026, 11), firstWeekday: DateTime.saturday), strings: strings),
    'the coach\'s voice report': CoachVoiceNoteCard(note: note, coachName: 'كريم', loadAudio: () async => throw StateError('no')),
    _buttons: DefaultTabController(
      length: 2,
      child: Column(children: [
        TextButton(onPressed: () {}, child: const Text('تخطي')),
        OutlinedButton(onPressed: () {}, child: const Text('شوف تقدمك')),
        const TabBar(tabs: [Tab(text: 'نظرة عامة'), Tab(text: 'القوة')]),
        Builder(builder: (context) => Text('الحصة الجاية: سكوات', style: TextStyle(color: context.accentText))),
      ]),
    ),
  };

  pages.forEach((name, page) {
    testWidgets('$name can be read on a dark phone', (tester) async {
      tester.view.physicalSize = const Size(1200, 6000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Directionality(
            textDirection: TextDirection.rtl, child: Scaffold(body: SingleChildScrollView(child: page))),
      ));
      await tester.pump(const Duration(seconds: 1));

      expect(hardToRead(tester, least: name == _buttons ? 4.5 : 3), isEmpty);
    });
  });
}

const _buttons = 'plain buttons and tabs';
