import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/membership/presentation/providers/membership_providers.dart';
import 'package:gymapp_trainee/features/progress/presentation/providers/exercise_progress_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/session_detail_screen.dart';

import '../../exercise_progress_fixtures.dart';
import '../../phone/member_fixtures.dart';
import '../../phone/phone_harness.dart';
import '../home/journey_fixtures.dart';

final _day = DateTime(2026, 11, 8, 18, 30);

/// A done session with coach t1. 's3' is on the coach's exercise board, 'x4' is not.
SessionDetailModel _session({String id = 'x4', String status = 'Completed'}) => SessionDetailModel(
      id: id,
      gymId: 'g1',
      trainerId: 't1',
      memberId: 'm1',
      scheduledAt: _day,
      durationMinutes: 60,
      sessionType: 'PersonalTraining',
      status: status,
      createdAt: _day,
    );

SessionExerciseLogModel _exercise(String name, int order, {String reps = '10', double? weight}) => SessionExerciseLogModel(
      id: name,
      sessionId: 'x4',
      exerciseName: name,
      orderIndex: order,
      sets: 3,
      reps: reps,
      weight: weight,
      createdAt: _day,
    );

Future<void> _open(WidgetTester tester, SessionDetailModel session, {List<Override> more = const [], String locale = 'en'}) =>
    PhoneScene(SessionDetailScreen(sessionId: session.id), locale: Locale(locale), textScale: 1, overrides: [
      ...ptMember(runningPackage),
      sessionDetailProvider.overrideWith((ref, id) async => session),
      gymSessionPolicyProvider.overrideWith((ref) async => const GymSessionPolicyModel(
          gymId: 'g1', cancellationWindowHours: 24, noshowThreshold: 3, noshowWindowDays: 30, noshowAction: 'None')),
      ...more,
    ]).show(tester, const Phone('tall', Size(400, 2400)));

void main() {
  group('a done session', _doneTests);
  group('a session the member did not attend', _objectedTests);
  group('what the coach recorded', _exerciseTests);
  group('who the coach was', _coachTests);
}

void _doneTests() {
  // One tap on "hard" is not all there is to say: the note to the coach is still open.
  for (final (log, label) in const [
    (SessionMemberLogModel(id: 'l', perceivedExertion: 9), 'Write your coach a note'),
    (SessionMemberLogModel(id: 'l', perceivedExertion: 9, personalNotes: 'My knee hurt'), 'What you sent'),
  ]) {
    testWidgets('with the note "${log.personalNotes}" offers "$label"', (tester) async {
      await _open(tester, _session().copyWith(memberLog: log));

      expect(find.text(label), findsOneWidget);
    });
  }

  testWidgets('on the coach\'s board opens as the full recap', (tester) async {
    await _open(tester, _session(id: 's3'));

    expect(find.byKey(const Key('session_meta_line')), findsOneWidget);
    expect(find.byKey(const Key('session_summary_card')), findsNothing);
    expect(find.textContaining('Great energy today'), findsOneWidget);
  });

  testWidgets('the recap adds the technique notes it does not show itself', (tester) async {
    const log = SessionTrainerLogModel(id: 'l1', techniqueNotes: 'Keep your elbows in');
    await _open(tester, _session(id: 's3').copyWith(trainerLog: log));

    expect(find.text('Keep your elbows in'), findsOneWidget);
  });

  testWidgets('without recorded exercises says where the numbers will come from', (tester) async {
    await _open(tester, _session());

    expect(find.byKey(const Key('session_no_numbers_note')), findsOneWidget);
    expect(find.text('Write your coach a note'), findsOneWidget);
  });

  testWidgets('names what the session was about only when the coach said so', (tester) async {
    await _open(tester, _session().copyWith(focus: ' Back day '));
    expectTexts(['Focus', 'Back day']);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _session().copyWith(focus: ' '));
    expect(find.text('Focus'), findsNothing);
  });

  testWidgets('what the coach typed while recording the session is their note, not what it was planned for', (tester) async {
    await _open(tester, _session().copyWith(focus: 'Add 2 kg next time', isQuickLog: true));

    expectTexts(["Coach's note", 'Add 2 kg next time']);
    expect(find.text('Focus'), findsNothing);
  });

  testWidgets('a session still to come asks for no rating and promises no numbers', (tester) async {
    await _open(tester, _session(id: 's3', status: 'Confirmed'));

    expect(find.byKey(const Key('session_summary_card')), findsOneWidget);
    expect(find.byKey(const Key('session_no_numbers_note')), findsNothing);
    expect(find.text('Write your coach a note'), findsNothing);
  });
}

void _objectedTests() {
  // It read "Completed", asked for a rating of the coach and, once taken back, for the numbers.
  for (final (answer, status, says) in const [
    ('Disputed', 'قيد المراجعة', 'قلت إنك ماحضرتش الحصة دي'),
    ('Reversed', 'اترجّعت', 'مش محسوبة من باقتك'),
  ]) {
    testWidgets('and is now $answer says where it stands and asks for no rating', (tester) async {
      await _open(tester, _session(id: 's3').copyWith(memberConfirmation: answer), locale: 'ar');

      expect(find.text(status), findsOneWidget);
      expect(find.textContaining(says), findsOneWidget);
      expect(find.text('أضف تقييمك'), findsNothing);
      expect(find.byKey(const Key('session_no_numbers_note')), findsNothing);
      expect(find.byKey(const Key('session_meta_line')), findsNothing, reason: 'nor is it told as a session they had');
    });
  }
}

void _exerciseTests() {
  /// Exercises the board does not hold, as when the board is slow or off.
  Future<void> openWith(WidgetTester tester, List<SessionExerciseLogModel> exercises, {String locale = 'en'}) =>
      _open(tester, _session().copyWith(exerciseLogs: exercises), locale: locale);

  testWidgets('lists the exercises in the order they were done', (tester) async {
    await openWith(tester, [_exercise('Row', 1), _exercise('Bench', 0)]);

    expect(tester.getTopLeft(find.text('Bench')).dy, lessThan(tester.getTopLeft(find.text('Row')).dy));
    expect(find.byKey(const Key('session_no_numbers_note')), findsNothing);
  });

  testWidgets('shows sets, the reps of each set and the weight', (tester) async {
    await openWith(tester, [_exercise('Bench', 0, reps: '10,8, 6', weight: 62.5)]);

    expectTexts(['3', '10 • 8 • 6', '62.5 kg']);
  });

  testWidgets('shows every set as the coach wrote it, with the note on that set', (tester) async {
    await openWith(tester, [
      _exercise('Bench', 0).copyWith(setEntries: const [
        ExerciseSetEntryModel(reps: 10, weight: 70),
        ExerciseSetEntryModel(reps: 8, weight: 72.5, note: 'Last two with help'),
        ExerciseSetEntryModel(reps: 12),
      ]),
    ]);

    expectTexts(['S1', '10 reps × 70 kg', 'S2', '8 reps × 72.5 kg', 'Last two with help', 'S3', '12 reps']);
  });

  testWidgets('a hold reads as time: seconds under a minute, minutes from there', (tester) async {
    await openWith(tester, [
      _exercise('Plank', 0).copyWith(measure: 'time', setEntries: const [
        ExerciseSetEntryModel(seconds: 45),
        ExerciseSetEntryModel(seconds: 60),
        ExerciseSetEntryModel(seconds: 65, weight: 10),
      ]),
    ]);

    expectTexts(['45s', '1:00', '1:05 + 10 kg']);
  });

  testWidgets('names the exercise in Arabic when it has an Arabic name', (tester) async {
    await openWith(tester, [_exercise('Bench', 0).copyWith(exerciseNameAr: 'ضغط صدر'), _exercise('Row', 1).copyWith(exerciseNameAr: ' ')],
        locale: 'ar');

    expectTexts(['ضغط صدر', 'Row']);
  });

  testWidgets('shows the coach\'s notes that were written, and says so when there are none', (tester) async {
    const written = SessionTrainerLogModel(id: 'l', feedback: 'Strong day', areasToImprove: ' ', clientEffortRating: 4);
    await _open(tester, _session().copyWith(trainerLog: written));
    expectTexts(['Feedback', 'Strong day', 'Effort rating', '4/5']);
    expect(find.text('Areas to improve'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _session().copyWith(trainerLog: const SessionTrainerLogModel(id: 'l')));
    expectTexts(['Trainer did not add any notes']);
  });
}

void _coachTests() {
  testWidgets('is the one who gave this session, not the coach of today', (tester) async {
    final before = finishedPackage.copyWith(trainerId: 't0', trainerName: 'Omar');
    await _open(tester, _session().copyWith(trainerId: 't0'), more: [
      allPackagesProvider.overrideWith((ref) async => [runningPackage, before]),
    ]);

    expectTexts(['Omar']);
    expect(find.text('Bassem'), findsNothing);
  });

  testWidgets('the board of a gym that keeps exercises off is never asked for', (tester) async {
    var asked = 0;
    await _open(tester, _session(id: 's3'), more: [
      featureFlagServiceProvider.overrideWithValue(FakeFlags.without(FeatureFlagKeys.ptExerciseProgress)),
      myExerciseProgressProvider.overrideWith((ref) async {
        asked++;
        return trialBoard(paid: true);
      }),
    ]);

    expect(asked, 0);
    expect(find.byKey(const Key('session_summary_card')), findsOneWidget);
  });
}
