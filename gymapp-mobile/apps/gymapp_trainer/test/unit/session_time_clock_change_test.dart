import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/record_session/session_time_draft.dart';

/// Egypt moves its clocks twice a year (last Friday of April, last Thursday of October), so a day
/// is not always 24 hours. "Yesterday" and "7 days back" are calendar days all the same. The
/// phone's own time zone decides whether the old code was wrong: run with `TZ=Africa/Cairo` to
/// see it, as a coach's phone would.
void main() {
  for (final (what, now, yesterday, weekAgo) in [
    ('the day after clocks go forward', DateTime(2026, 4, 25, 18), DateTime(2026, 4, 24), DateTime(2026, 4, 18)),
    ('the day after clocks go back', DateTime(2026, 10, 30, 18), DateTime(2026, 10, 29), DateTime(2026, 10, 23)),
    ('the first day of a year', DateTime(2027, 1, 1, 0, 20), DateTime(2026, 12, 31), DateTime(2026, 12, 25)),
  ]) {
    test('yesterday and a week ago are calendar days on $what', () {
      final draft = SessionTimeDraft(now);
      String day(DateTime d) => '${d.year}-${d.month}-${d.day}';

      expect((day(draft.yesterday), day(draft.firstDay)), (day(yesterday), day(weekAgo)));
    });

    test('a session 7 days old can still be recorded on $what, 8 days cannot', () {
      final draft = SessionTimeDraft(now)..setDay(weekAgo);
      expect(draft.issue, isNull);

      draft.setDay(DateTime(weekAgo.year, weekAgo.month, weekAgo.day - 1));
      expect(draft.issue, SessionTimeIssue.tooOld);
    });
  }

  test('going back to today after looking at another day is "now" again, unless a time was picked', () {
    final now = DateTime(2026, 11, 12, 18, 10);
    final looked = SessionTimeDraft(now)
      ..setDay(DateTime(2026, 11, 10))
      ..setDay(now);
    expect((looked.isNow, looked.toPayload()['startTime']), (true, '18:00:00'));

    final picked = SessionTimeDraft(now)
      ..setStart(const TimeOfDay(hour: 9, minute: 0))
      ..setDay(DateTime(2026, 11, 10))
      ..setDay(now);
    expect((picked.isNow, picked.toPayload()['startTime']), (false, '09:00:00'));
  });
}
