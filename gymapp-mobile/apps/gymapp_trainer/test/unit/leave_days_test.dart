import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/leave_days.dart';

/// The clocks in Cairo go forward on Friday 30 April 2027 and back at the end of Thursday
/// 28 October 2027. Run with TZ=Africa/Cairo, as CI does; elsewhere these are ordinary days.
void main() {
  List<String> daysOff(DateTime from, DateTime to, {List<DateTime> alreadyOff = const []}) =>
      [for (final d in newLeaveDays(DateTimeRange(start: from, end: to), alreadyOff: alreadyOff)) apiDate(d)];

  test('the last day of a leave over the night the clocks go forward is taken off too', () {
    expect(daysOff(DateTime(2027, 4, 29), DateTime(2027, 5, 1)), ['2027-04-29', '2027-04-30', '2027-05-01']);
  });

  test('a leave over the night the clocks go back asks for each day once', () {
    expect(daysOff(DateTime(2027, 10, 28), DateTime(2027, 10, 30)), ['2027-10-28', '2027-10-29', '2027-10-30']);
  });

  test('a day that is already off is not asked for again', () {
    expect(daysOff(DateTime(2027, 3, 4), DateTime(2027, 3, 6), alreadyOff: [DateTime(2027, 3, 5)]),
        ['2027-03-04', '2027-03-06']);
  });
}
