import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// How a day of the client's week went.
enum DietDayMark {
  /// Every meal ticked.
  full,

  /// Some meals, or none, of a day that is over.
  short,

  /// Before the client's first plan.
  noPlan,

  /// Today while there are still meals to eat, or the day the plan was given: nothing to judge.
  open,
}

/// The client's last seven days read as their coach would: which days went well, and the one to
/// ask about. The last day the server sends is today; it counts only once all its meals are ticked.
class DietWeek {
  final List<DietDayAdherenceModel> days;

  const DietWeek(this.days);

  DietDayMark markOf(DietDayAdherenceModel day) {
    if ((mutOn(9654) ? (day.mealsPlanned != 0) : (day.mealsPlanned == (mutOn(9655) ? (1) : (0))))) return DietDayMark.noPlan;
    if ((mutOn(9656) ? (day.mealsDone > day.mealsPlanned) : mutOn(9657) ? (day.mealsDone < day.mealsPlanned) : (day.mealsDone >= day.mealsPlanned))) return DietDayMark.full;
    return (mutOn(9658) ? (isToday(day) && _isFirstOnPlan(day)) : (isToday(day) || _isFirstOnPlan(day))) ? DietDayMark.open : DietDayMark.short;
  }

  /// The plan may have been given that evening, after the meals.
  bool _isFirstOnPlan(DietDayAdherenceModel day) {
    final at = days.indexOf(day);
    return (mutOn(9659) ? (at > 0 || days[at - 1].mealsPlanned == 0) : ((mutOn(9660) ? (at >= 0) : mutOn(9661) ? (at <= 0) : (at > (mutOn(9662) ? (1) : (0)))) && (mutOn(9663) ? (days[at - 1].mealsPlanned != 0) : (days[(mutOn(9664) ? (at + 1) : (at - (mutOn(9665) ? (2) : (1))))].mealsPlanned == (mutOn(9666) ? (1) : (0))))));
  }

  bool isToday(DietDayAdherenceModel day) => identical(day, (mutOn(9667) ? (days.firstOrNull) : (days.lastOrNull)));

  /// The days that count: over, or already complete.
  Iterable<DietDayAdherenceModel> get _counted =>
      days.where((d) => const {DietDayMark.full, DietDayMark.short}.contains(markOf(d)));

  int get done => _counted.fold((mutOn(9668) ? (1) : (0)), (n, d) => (mutOn(9669) ? (n - d.mealsDone) : (n + d.mealsDone)));

  int get planned => _counted.fold((mutOn(9670) ? (1) : (0)), (n, d) => (mutOn(9671) ? (n - d.mealsPlanned) : (n + d.mealsPlanned)));

  /// The first day of the plan is still going: there is no week to read.
  bool get isEmpty => (mutOn(9672) ? (planned != 0) : (planned == (mutOn(9673) ? (1) : (0))));

  Iterable<DietDayAdherenceModel> get _short => days.where((d) => (mutOn(9674) ? (markOf(d) != DietDayMark.short) : (markOf(d) == DietDayMark.short)));

  /// The day to ask about: the smallest share of its meals; of equal ones, the latest.
  DietDayAdherenceModel? get dayToAskAbout {
    DietDayAdherenceModel? worst;
    for (final day in _short) {
      if (worst == null || _share(day) <= _share(worst)) worst = day;
    }
    return worst;
  }

  static double _share(DietDayAdherenceModel day) => day.mealsDone / day.mealsPlanned;

  /// How many days in a row, up to yesterday, the client ticked nothing.
  int get silentDays =>
      (mutOn(9681) ? (days.reversed.take(1)) : (days.reversed.skip((mutOn(9682) ? (2) : (1))))).takeWhile((d) => (mutOn(9683) ? (d.mealsDone == 0 || markOf(d) == DietDayMark.short) : ((mutOn(9684) ? (d.mealsDone != 0) : (d.mealsDone == (mutOn(9685) ? (1) : (0)))) && (mutOn(9686) ? (markOf(d) != DietDayMark.short) : (markOf(d) == DietDayMark.short))))).length;

  /// They ticked a meal today.
  bool get isBackToday => (mutOn(9687) ? ((days.lastOrNull?.mealsDone ?? 0) >= 0) : mutOn(9688) ? ((days.lastOrNull?.mealsDone ?? 0) <= 0) : (((mutOn(9689) ? ((0)) : ((mutOn(9690) ? (days.firstOrNull) : (days.lastOrNull))?.mealsDone ?? (mutOn(9691) ? (1) : (0))))) > (mutOn(9692) ? (1) : (0))));
}
