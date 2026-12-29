import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'board_fixtures.dart';
import 'exercise_progress_view_test.dart' show pump;

/// The recap of the third session, as the coach or (with [forMember]) the member opens it.
SessionRecapView _recap({VoidCallback? onShare, String? coach = 'Ahmed Samir', bool arabic = false, bool forMember = false}) {
  final board = trialBoard();
  return SessionRecapView(
    board: board,
    session: board.sessions.firstWhere((s) => s.sessionId == 's3'),
    strings: ExerciseProgressStrings(arabic),
    coachName: coach,
    onShare: onShare,
    forMember: forMember,
  );
}

SessionRecapView _firstSessionInArabic() {
  final board = trialBoard();
  return SessionRecapView(
    board: board,
    session: board.sessions.firstWhere((s) => s.sessionId == 's1'),
    strings: ExerciseProgressStrings(true),
    forMember: true,
  );
}

void _headerTests() {
  testWidgets('hero leads with kilos lifted and the went-up tile', (tester) async {
    await pump(tester, _recap());

    expect(find.byKey(const Key('recap_volume')), findsOneWidget);
    expect(find.text('kg lifted this session'), findsOneWidget);
    expect(find.text('Went up'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the very first session is not read back as "0 went up"', (tester) async {
    await pump(tester, _firstSessionInArabic());

    expect(find.text('اتحسنت'), findsNothing);
    expect(find.textContaining('0 من'), findsNothing);
    expect(find.text('التمارين'), findsOneWidget);
  });

  testWidgets('a member opening a session of weeks ago is never told it was today', (tester) async {
    await pump(tester, _recap(forMember: true, arabic: true));
    expect(find.text('رفعت في الحصة دي'), findsOneWidget);
    await tester.tap(find.text('3 مجموعات').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('النهارده'), findsNothing);
    expect(find.text('الحصة دي'), findsWidgets);
  });
}

void _coachCardTests() {
  testWidgets('coach card (with name) comes before the exercises', (tester) async {
    await pump(tester, _recap());

    final coach = find.byKey(const Key('recap_coach_name'));
    expect(find.text('Coach Ahmed Samir'), findsOneWidget);
    expect(find.text('AS'), findsOneWidget);
    final firstExercise = find.byType(RecapExerciseCard).first;
    expect(tester.getTopLeft(coach).dy, lessThan(tester.getTopLeft(firstExercise).dy));
  });

  testWidgets("the coach's two letters stay apart in Arabic instead of making a word", (tester) async {
    await pump(tester, _recap(coach: 'منى عادل', arabic: true));

    expect(find.text('م\u200Cع'), findsOneWidget);
  });

  testWidgets('without a coach name (coach app) the card keeps its neutral title', (tester) async {
    await pump(tester, _recap(coach: null));
    expect(tester.widget<Text>(find.byKey(const Key('recap_coach_name'))).data, ExerciseProgressStrings(false).coachRecap);
    expect(find.textContaining('Coach '), findsNothing);
  });
}

void _exerciseCardTests() {
  testWidgets('share button on the record only when a handler is given', (tester) async {
    await pump(tester, _recap());
    expect(find.byKey(const Key('recap_share_record')), findsNothing);

    var shared = 0;
    await pump(tester, _recap(onShare: () => shared++));
    await tester.tap(find.byKey(const Key('recap_share_record')));
    expect(shared, 1);
  });

  testWidgets('sets fold behind a toggle; top set, delta chip and bars show up front', (tester) async {
    await pump(tester, _recap());

    expect(find.text('10×62.5 kg'), findsWidgets);
    expect(find.text('+2.5 kg'), findsOneWidget);
    expect(find.text('Last time'), findsOneWidget);
    expect(find.text('SET'), findsNothing);

    await tester.tap(find.byKey(const Key('recap_sets_toggle_bench press')));
    await tester.pumpAndSettle();
    expect(find.text('SET'), findsOneWidget);
    expect(find.text('Hide sets'), findsOneWidget);
  });

  testWidgets('Arabic renders without overflow', (tester) async {
    await pump(tester, _recap(arabic: true), arabic: true);
    expect(find.text('كابتن Ahmed Samir'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void main() {
  _headerTests();
  _coachCardTests();
  _exerciseCardTests();
}
