import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'journey_fixtures.dart';

void main() {
  test('the coach measures the first check-in, and may redo it that day only', () {
    bool mayMeasure(List<BodyMetricEntryModel> entries) => journeyOf(entries).coachMayMeasure(DateTime(2026, 12, 26, 21, 30));

    expect(mayMeasure([]), isTrue, reason: 'nothing measured yet');
    expect(mayMeasure([weighIn('2026-12-26', 90)]), isTrue, reason: 'measured today');
    expect(mayMeasure([weighIn('2026-12-25', 90)]), isFalse, reason: 'the next ones are the member\'s own');
    expect(mayMeasure([weighIn('2026-12-01', 92), weighIn('2026-12-26', 90)]), isFalse);
    expect(mayMeasure([weighIn('2026-12-01', 92, self: true)]), isTrue, reason: 'weighed alone before the first session');
  });

  test('two check-ins of the same day are read in the order they were saved', () {
    BodyMetricEntryModel at(int hour, double kg) => weighIn('2026-12-01', kg).copyWith(createdAt: DateTime(2026, 12, 1, hour));

    final journey = journeyOf([at(20, 91), at(9, 92), weighIn('2026-11-01', 95)]);

    expect(journey.entries.map((e) => e.weight), [95, 92, 91]);
    expect(journey.currentWeight, 91);
  });

  test("saving a day again keeps that day's note, and never brings another day's", () {
    final journey = journeyOf([
      weighIn('2026-11-26', 93).copyWith(notes: 'من شهر'),
      weighIn('2026-12-26', 90).copyWith(notes: ' بعد السفر '),
    ]);
    final form = MeasurementFormController()..fillFromDay(journey, DateTime(2026, 12, 26));
    addTearDown(form.dispose);

    expect((form.reading()['weight'], form.reading()['notes']), (90, 'بعد السفر'));

    final typed = MeasurementFormController()..notes.text = 'جديدة';
    addTearDown(typed.dispose);
    typed.fillFromDay(journey, DateTime(2026, 12, 26));
    expect(typed.reading()['notes'], 'جديدة', reason: 'what was just typed is not replaced');
  });

  test('an empty form cannot be saved and can be left; one number is enough to save', () {
    final form = MeasurementFormController();
    addTearDown(form.dispose);
    expect((form.canSubmit, form.isDirty), (false, false));

    form.notes.text = 'ملاحظة';
    expect((form.canSubmit, form.isDirty), (false, true), reason: 'a note alone is not a check-in');

    form.fields[ProgressMetric.weight]!.text = '90';
    expect(form.canSubmit, isTrue);
  });

  test('units follow what was recorded: pounds and inches are not shown as kilos and centimetres', () {
    final pounds = weighIn('2026-12-01', 200).copyWith(weightUnit: 'Lbs');
    final inches = entry('2026-12-01', {ProgressMetric.waist: 34});

    expect(ProgressMetric.weight.unitFor(pounds), 'lb');
    expect(ProgressMetric.waist.unitFor(inches.copyWith(measurements: inches.measurements!.copyWith(measurementUnit: 'Inches'))), 'in');
    expect((ProgressMetric.weight.unitFor(null), ProgressMetric.waist.unitFor(null)), ('kg', 'cm'));
  });
}
