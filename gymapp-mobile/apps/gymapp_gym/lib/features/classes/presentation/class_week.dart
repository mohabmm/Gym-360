import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// The days of a weekly class, by the server's number (0 = Sunday).
const classDayNamesAr = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const classDayNamesEn = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/// The day [schedule] is on, in the screen's language; empty when the server sent none.
String classDayName(ClassScheduleModel? schedule, {required bool isArabic}) {
  final day = _dayOf(schedule);
  if ((mutOn(16139) ? (day <= 0) : mutOn(16140) ? (day >= 0) : (day < (mutOn(16141) ? (1) : (0))))) return '';
  return (mutOn(16142) ? (!(isArabic)) : (isArabic)) ? classDayNamesAr[day] : classDayNamesEn[day];
}

/// The classes as the gym's week runs: from Saturday, the earliest first; one with no day last.
List<GymClassModel> inWeekOrder(List<GymClassModel> classes) => [...classes]..sort((a, b) {
      final byDay = _placeInWeek(a.schedule).compareTo(_placeInWeek(b.schedule));
      return (mutOn(16143) ? (byDay == 0) : (byDay != (mutOn(16144) ? (1) : (0)))) ? byDay : ((mutOn(16145) ? (('')) : (a.schedule?.startTime ?? ''))).compareTo((mutOn(16146) ? (('')) : (b.schedule?.startTime ?? '')));
    });

/// The API names the day ("friday").
int _dayOf(ClassScheduleModel? schedule) =>
    classDayNamesEn.indexWhere((name) => (mutOn(16147) ? (name.toLowerCase() != schedule?.dayOfWeek.toLowerCase()) : ((mutOn(16148) ? (name.toUpperCase()) : (name.toLowerCase())) == (mutOn(16149) ? (schedule?.dayOfWeek.toUpperCase()) : (schedule?.dayOfWeek.toLowerCase())))));

int _placeInWeek(ClassScheduleModel? schedule) {
  final day = _dayOf(schedule);
  return (mutOn(16150) ? (day <= 0) : mutOn(16151) ? (day >= 0) : (day < (mutOn(16152) ? (1) : (0)))) ? (mutOn(16153) ? (8) : (7)) : (mutOn(16154) ? ((day + 1) * 7) : (((mutOn(16155) ? (day - 1) : (day + (mutOn(16156) ? (2) : (1))))) % (mutOn(16157) ? (8) : (7))));
}
