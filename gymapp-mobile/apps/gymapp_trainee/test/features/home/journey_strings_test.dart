import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainee/features/home/domain/journey_snapshot.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/journey_strings.dart';

/// The "so far" line of the member home. In Arabic the tonnage must not come right after
/// «و»: next to digits that letter read like a stray "g" ("13.6g طن").
void main() {
  test('the word under a big number agrees with it', () {
    expect([1, 2, 3, 10, 11].map(ArabicCount.sessions.noun), ['حصة', 'حصص', 'حصص', 'حصص', 'حصة']);
  });

  test('the last session with numbers is not called the last session when a newer one has none', () {
    JourneySnapshot trained(DaysSince days) => JourneySnapshot(stage: JourneyStage.active, daysSince: days);
    const s = JourneyStrings(true);

    expect(s.latestSession(trained((latest: 0, trained: 0))), 'آخر حصة · النهارده');
    expect(s.latestSession(trained((latest: 2, trained: 0))), 'آخر أرقام سجّلها الكابتن · من يومين');
  });

  JourneySnapshot finished({required int sessions, required double tonnes}) =>
      JourneySnapshot(stage: JourneyStage.finished, totalSessions: sessions, tonnes: tonnes);

  test('Arabic: sessions first, then the tonnes in their own clause', () {
    final body = JourneyStrings(true).finishedBody(finished(sessions: 10, tonnes: 13.62));

    expect(body, startsWith('10 حصص مع مدربك لحد دلوقتي، رفعت فيهم 13.6 طن.'));
    expect(RegExp(r'و\d').hasMatch(body), isFalse);
  });

  test('Arabic: under a tonne the line only counts the sessions', () {
    final body = JourneyStrings(true).finishedBody(finished(sessions: 2, tonnes: 0.4));
    expect(body, startsWith('حصتين مع مدربك لحد دلوقتي.'));
  });

  test('English keeps its wording', () {
    final body = JourneyStrings(false).finishedBody(finished(sessions: 10, tonnes: 13.62));
    expect(body, startsWith('10 sessions and 13.6 tonnes with your coach so far.'));
  });
}
