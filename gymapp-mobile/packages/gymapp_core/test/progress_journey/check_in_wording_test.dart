import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'journey_fixtures.dart';

void main() {
  final ar = MeasurementFormStrings(true);
  final en = MeasurementFormStrings(false);
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  test('the next check-in is due two weeks after the last one, to the day', () {
    int? left(String last, DateTime now) => daysToNextCheckIn(journeyOf([weighIn('2026-01-01', 95), weighIn(last, 90)]), now);

    expect(left('2026-12-13', DateTime(2026, 12, 26, 23)), 1);
    expect(left('2026-12-13', DateTime(2026, 12, 27, 0, 5)), 0);
    expect(left('2026-12-20', DateTime(2027, 1, 1)), 2, reason: 'over the new year');
    expect(left('2026-04-20', DateTime(2026, 5, 4)), 0, reason: "over Egypt's clock change, one hour short");
    expect(daysToNextCheckIn(journeyOf([]), DateTime(2026, 12, 27)), isNull, reason: 'before the first one');
  });

  test('how long ago the last check-in was counts whole days over the clock change', () {
    expect(en.lastCheckIn(DateTime(2026, 4, 20), DateTime(2026, 5, 4)), endsWith('14 days ago'));
    expect(ar.lastCheckIn(DateTime(2026, 12, 26), DateTime(2026, 12, 27, 1)), endsWith('منذ يوم'));
  });

  // "أحسنت! 3 تحسّن" and "3 قياس".
  test('what improved and what was filled are counted in the right Arabic form', () {
    expect([1, 2, 3, 11].map(ar.savedTitle), [
      'أحسنت! تحسّن واحد منذ آخر قياس',
      'أحسنت! تحسّنين منذ آخر قياس',
      'أحسنت! 3 تحسّنات منذ آخر قياس',
      'أحسنت! 11 تحسّن منذ آخر قياس',
    ]);
    expect(ar.savedTitle(0), 'تم حفظ القياس', reason: 'no praise when nothing improved');
    expect([1, 2, 4, 12].map(ar.filled), ['قياس واحد', 'قياسين', '4 قياسات', '12 قياس']);
  });

  test('the day of a check-in reads "today" only for today', () {
    final now = DateTime(2026, 12, 27, 9);
    expect(en.dateLabel(DateTime(2026, 12, 27), now), en.today);
    expect([DateTime(2026, 12, 26), DateTime(2026, 11, 27), DateTime(2025, 12, 27)].map((d) => en.dateLabel(d, now)),
        ['Sat 26 Dec', 'Fri 27 Nov', 'Sat 27 Dec']);
  });

  test('the saved line lists the first three changes only', () {
    LiveChange down(ProgressMetric m) => LiveChange(m, const MetricValue(-1, MetricValue.kg), ChangeTone.good);
    final line = en.savedSummary([ProgressMetric.weight, ProgressMetric.waist, ProgressMetric.chest, ProgressMetric.hips].map(down).toList());

    expect(line, 'Measurements saved · Weight ↓ 1 kg · Waist ↓ 1 kg · Chest ↓ 1 kg');
  });

  group("the member's weight in words", () {
    const s = ProgressJourneyStrings(true);
    MetricChange weight(double from, double to, ChangeTone tone) =>
        MetricChange(metric: ProgressMetric.weight, first: from, latest: to, unit: 'kg', tone: tone);

    test('praise only when it went towards the goal; the wrong way is said plainly', () {
      expect(s.changeHeadline(weight(92, 90, ChangeTone.good)), 'نزلت 2 كجم');
      expect(s.changeHeadline(weight(60, 62, ChangeTone.good)), 'زدت 2 كجم');
      expect(s.changeHeadline(weight(90, 91, ChangeTone.bad)), 'وزنك زاد 1 كجم');
      expect(s.changeHeadline(weight(60, 58, ChangeTone.bad)), 'وزنك نزل 2 كجم');
      expect(s.changeHeadline(weight(90, 90, ChangeTone.neutral)), 'وزنك ثابت');
    });

    test('days since the start in the right form', () {
      String since(int days) => s.daysAgo(Duration(days: days));
      expect([0, 1, 2, 10, 11].map(since), ['اليوم', 'منذ يوم', 'منذ يومين', 'منذ 10 أيام', 'منذ 11 يومًا']);
      expect([1, 2].map((d) => s.sinceDayOne(Duration(days: d))), ['بدأت امبارح', 'من اليوم الأول · يومين']);
    });

    test('an arrow says which way a number went, and a hair of a change is no change', () {
      expect(s.delta(const MetricValue(-1.2, 'kg')), '↓ 1.2 كجم');
      expect(s.delta(const MetricValue(2, 'cm')), '↑ 2 سم');
      expect(s.delta(const MetricValue(0.04, 'kg')), s.noChange);
    });
  });

  test('weeks to the event in words; the last week is "this week"', () {
    GoalRoadmap inWeeks(int weeks) => GoalRoadmap(
        eventType: GoalEventType.summer, eventDate: DateTime(2027, 6, 1), weeksLeft: weeks, phases: GoalRoadmap.phasesFor(weeks));
    const s = GoalRoadmapStrings(true);

    expect([1, 2, 3, 10, 11].map((w) => s.countdown(inWeeks(w)).split(' · ').last),
        ['الأسبوع ده', 'فاضل أسبوعين', 'فاضل 3 أسابيع', 'فاضل 10 أسابيع', 'فاضل 11 أسبوع']);
    expect(s.headline(ProgressGoalType.loseFat, inWeeks(8), const WayToGo(toGo: 6)), startsWith('تنزل 6 كجم قبل'));
    expect(s.headline(ProgressGoalType.loseFat, inWeeks(8), const WayToGo(toGo: 0)), startsWith('تخس قبل'), reason: 'never "lose 0 kg"');
    expect(GoalRoadmap.phasesFor(13).map(s.weekRange), ['أسبوع 1', '2 – 4', '5 – 9', '10 – 13']);
  });
}
