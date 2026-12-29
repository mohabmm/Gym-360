import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/gamification/presentation/providers/gamification_providers.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/class_schedule_screen.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/session_feedback_screen.dart';

import '../../helpers/member_screen.dart';

void main() {
  group('rating a session', _feedbackTests);
  group('group classes', _classTests);
}

// ── Rating a session ────────────────────────────────────────────────────────────────────────

final _sessionPath = ApiEndpoints.sessionById(const SessionId('s1'));
final _ratingPath = ApiEndpoints.sessionMemberLog(const SessionId('s1'));

/// SessionDetailDto of a done session with the member's log as the server keeps it.
Map<String, dynamic> _doneSession(Map<String, dynamic>? memberLog) => {
      'id': 's1',
      'gymId': 'g1',
      'trainerId': 't1',
      'memberId': 'm1',
      'scheduledAt': '2026-12-20T16:30:00Z',
      'durationMinutes': 60,
      'sessionType': 'PersonalTraining',
      'status': 'Completed',
      'memberLog': memberLog,
      'exerciseLogs': <dynamic>[],
      'createdAt': '2026-12-18T10:00:00Z',
    };

/// MemberLogDto: one tap on "how hard was it" leaves [rating] empty.
Map<String, dynamic> _memberLog({int? rating, String? note}) => {
      'id': 'log-1',
      'rating': rating,
      'perceivedExertion': 9,
      'personalNotes': note,
      'discomfort': null,
      'satisfaction': rating,
      'loggedAt': '2026-12-20T18:00:00Z',
    };

Future<MemberScreen> _openFeedback(WidgetTester tester,
    {({int rating, String note})? sent, bool refuses = false, bool ratings = true}) async {
  final app = MemberScreen();
  app.server
    ..onGet(_sessionPath, respond: (_) => app.server.ok(_doneSession(_memberLog(rating: sent?.rating, note: sent?.note))))
    ..onPost(_ratingPath, respond: (_) => refuses ? app.server.error(500) : app.server.noContent());
  await app.open(
    tester,
    const SessionFeedbackScreen(sessionId: 's1'),
    overrides: [coachRatingsOnProvider.overrideWithValue(ratings)],
  );
  return app;
}

void _feedbackTests() {
  final send = find.text('ابعت لمدربك');
  const note = 'ملاحظة لمدربك (اختياري)';

  testWidgets('no star is filled in for the member, and nothing goes out until they say something', (tester) async {
    final app = await _openFeedback(tester);

    expect(find.byIcon(Icons.star), findsNothing);
    await tapAndSettle(tester, send);
    expect(app.sent('POST', _ratingPath), isEmpty);
  });

  testWidgets('sends the stars and the note, with the effort already tapped, then closes', (tester) async {
    final app = await _openFeedback(tester);
    await tester.tap(find.byKey(const Key('star_3')));
    await fillFields(tester, {note: 'حصة قوية'});
    await tapAndSettle(tester, send);

    expect(app.sent('POST', _ratingPath), [
      {'rating': 3, 'perceivedExertion': 9, 'personalNotes': 'حصة قوية'},
    ]);
    expect(MemberScreen.closed, findsOneWidget);
  });

  testWidgets('where the gym does not rate its coaches there are no stars, and the note still goes', (tester) async {
    final app = await _openFeedback(tester, ratings: false);
    expect(find.byKey(const Key('star_1')), findsNothing);
    expect(find.textContaining('تقييم'), findsNothing);

    await fillFields(tester, {note: 'ركبتي وجعتني'});
    await tester.pump();
    await tapAndSettle(tester, send);

    expect(app.sent('POST', _ratingPath), [
      {'perceivedExertion': 9, 'personalNotes': 'ركبتي وجعتني'},
    ]);
  });

  testWidgets('a session already rated and written about shows what was sent, not the form', (tester) async {
    await _openFeedback(tester, sent: (rating: 4, note: 'حصة قوية'));

    expect(send, findsNothing);
    expect(find.text('«حصة قوية»'), findsOneWidget);
  });

  testWidgets('a note the server did not keep says so and leaves the form open', (tester) async {
    await _openFeedback(tester, refuses: true);
    await tester.tap(find.byKey(const Key('star_5')));
    await tester.pump();
    await tapAndSettle(tester, send);

    expect(find.text(failedAr), findsOneWidget);
    expect(send, findsOneWidget);
  });
}

// ── Group classes ───────────────────────────────────────────────────────────────────────────

const _weekdays = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
final _classesPath = ApiEndpoints.gymClasses(const GymId('g1'));
final _bookPath = ApiEndpoints.bookGymClass(const GymId('g1'), const ClassId('Yoga'));

/// GymClassDto running [daysFromToday] days from today, [booked] of 10 places taken.
Map<String, dynamic> _class(String name, {int daysFromToday = 0, int booked = 4}) => {
      'id': name,
      'gymId': 'g1',
      'name': name,
      'description': null,
      'trainerId': 't1',
      'trainerName': 'كابتن عمر',
      'schedule': {
        'dayOfWeek': _weekdays[(DateTime.now().weekday - 1 + daysFromToday) % 7],
        'startTime': '18:30:00',
        'durationMinutes': 45,
        'isRecurring': true,
      },
      'capacity': 10,
      'waitlistEnabled': false,
      'status': 'Active',
      'bookedCount': booked,
      'createdAt': '2026-12-01T10:00:00Z',
    };

Future<MemberScreen> _openClasses(WidgetTester tester, List<Map<String, dynamic>> classes, {bool refuses = false}) async {
  final app = MemberScreen();
  app.server
    ..onGet(_classesPath, respond: (_) => app.server.ok(classes))
    ..onPost(_bookPath, respond: (_) => refuses ? app.server.error(400) : app.server.ok(null));
  await app.open(tester, const ClassScheduleScreen());
  return app;
}

void _classTests() {
  const booked = 'تم الحجز بنجاح';

  testWidgets('shows only the classes of the chosen day, with time, coach and free places', (tester) async {
    await _openClasses(tester, [_class('Yoga'), _class('Boxing', daysFromToday: 1)]);

    expect(find.text('Boxing'), findsNothing);
    for (final text in ['Yoga', '18:30', '45 دقيقة', 'كابتن عمر', 'متبقي 6']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    await tapAndSettle(tester, find.text('${DateTime.now().add(const Duration(days: 1)).day}'));
    expect(find.text('Boxing'), findsOneWidget);
    expect(find.text('Yoga'), findsNothing);
  });

  testWidgets('booking reaches the server for that class, says so and reads the places again', (tester) async {
    final app = await _openClasses(tester, [_class('Yoga')]);
    await tapAndSettle(tester, find.text('احجز'));

    expect(app.sent('POST', _bookPath), hasLength(1));
    expect(app.sent('GET', _classesPath), hasLength(2));
    expect(find.text(booked), findsOneWidget);
  });

  testWidgets('a booking the server refused is not called booked', (tester) async {
    await _openClasses(tester, [_class('Yoga')], refuses: true);
    await tapAndSettle(tester, find.text('احجز'));

    expect(find.text(failedAr), findsOneWidget);
    expect(find.text(booked), findsNothing);
  });

  testWidgets('a full class cannot be booked', (tester) async {
    await _openClasses(tester, [_class('Yoga', booked: 10)]);

    expect(find.text('مكتملة'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });
}
