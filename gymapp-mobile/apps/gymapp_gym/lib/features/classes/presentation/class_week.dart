import 'package:gymapp_core/gymapp_core.dart';

/// The days of a weekly class, by the server's number (0 = Sunday).
const classDayNamesAr = ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const classDayNamesEn = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

/// The day [schedule] is on, in the screen's language; empty when the server sent none.
String classDayName(ClassScheduleModel? schedule, {required bool isArabic}) {
  final day = _dayOf(schedule);
  if (day < 0) return '';
  return isArabic ? classDayNamesAr[day] : classDayNamesEn[day];
}

/// The classes as the gym's week runs: from Saturday, the earliest first; one with no day last.
List<GymClassModel> inWeekOrder(List<GymClassModel> classes) => [...classes]..sort((a, b) {
      final byDay = _placeInWeek(a.schedule).compareTo(_placeInWeek(b.schedule));
      return byDay != 0 ? byDay : (a.schedule?.startTime ?? '').compareTo(b.schedule?.startTime ?? '');
    });

/// The API names the day ("friday").
int _dayOf(ClassScheduleModel? schedule) =>
    classDayNamesEn.indexWhere((name) => name.toLowerCase() == schedule?.dayOfWeek.toLowerCase());

int _placeInWeek(ClassScheduleModel? schedule) {
  final day = _dayOf(schedule);
  return day < 0 ? 7 : (day + 1) % 7;
}
