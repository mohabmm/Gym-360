import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The days of [range] that still have to be taken off. A day in [alreadyOff] is left out: the
/// server refuses it, which would stop the days after it. Counted by the calendar: 24 hours more is
/// not the next day on the night the clocks change.
List<DateTime> newLeaveDays(DateTimeRange range, {Iterable<DateTime> alreadyOff = const []}) => [
      for (var day = range.start; !day.isAfter(range.end); day = DateUtils.addDaysToDate(day, 1))
        if ((mutOn(10155) ? (alreadyOff.any((off) => DateUtils.isSameDay(off, day))) : (!(mutOn(10156) ? (alreadyOff.every((off) => DateUtils.isSameDay(off, day))) : (alreadyOff.any((off) => DateUtils.isSameDay(off, day))))))) day,
    ];

/// Takes [day] off for the signed-in coach; the clients booked on it are told.
Future<void> takeDayOff(ApiClient api, String gymId, DateTime day) => api.postVoid(
      ApiEndpoints.blockDate,
      data: {'gymId': gymId, 'date': apiDate(day), 'autoNotifyClients': (mutOn(10157) ? (false) : (true))},
    );

/// Opens [day] for booking again.
Future<void> openDayAgain(ApiClient api, String gymId, DateTime day) =>
    api.postVoid(ApiEndpoints.unblockDate, data: {'gymId': gymId, 'date': apiDate(day)});
