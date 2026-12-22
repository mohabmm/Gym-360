import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/scheduling/domain/session_glance.dart';

import '../../exercise_progress_fixtures.dart';
import '../../phone/session_fixtures.dart';
import '../home/journey_fixtures.dart';

void main() {
  final sessions = fiveLoggedSessions();
  final book = SessionsBook(board: trialBoard(paid: true), packages: [runningPackage.copyWith(trainerId: 't1')], fallbackCoach: 'Ali');

  test('a session with recorded exercises carries its exercises, kilos and records', () {
    final glance = book.glance(sessions.firstWhere((s) => s.id == 's3'));

    expect((glance.hasNumbers, glance.exercises, glance.volumeKg, glance.records), (true, 1, 1875.0, 1));
  });

  test('a session without recorded exercises shows no numbers, only who ran it', () {
    final glance = book.glance(sessions.firstWhere((s) => s.id == 'x4'));

    expect((glance.hasNumbers, glance.exercises, glance.volumeKg, glance.coach), (false, 0, 0.0, 'Bassem'));
  });

  test('the coach falls back to the member\'s coach when no package names the session\'s trainer', () {
    const noPackages = SessionsBook(fallbackCoach: 'Ali');

    expect(noPackages.glance(sessions.first).coach, 'Ali');
  });

  test('a session the desk reversed is listed but not counted', () {
    final withReversed = [...sessions, loggedSession('r1', DateTime(2026, 11, 20), confirmation: 'Reversed')];

    expect(SessionsBook.logged(withReversed).length, 6);
    expect(SessionsBook.attended(withReversed), 5);
    expect(SessionsBook.logged(withReversed).first.id, 'r1');
  });
}
