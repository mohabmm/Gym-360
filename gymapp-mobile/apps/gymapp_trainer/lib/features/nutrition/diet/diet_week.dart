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
    if ((mutOn(9458) ? (day.mealsPlanned != 0) : (day.mealsPlanned == (mutOn(9459) ? (1) : (0))))) return DietDayMark.noPlan;
    if ((mutOn(9460) ? (day.mealsDone > day.mealsPlanned) : mutOn(9461) ? (day.mealsDone < day.mealsPlanned) : (day.mealsDone >= day.mealsPlanned))) return DietDayMark.full;
    return (mutOn(9462) ? (isToday(day) && _isFirstOnPlan(day)) : (isToday(day) || _isFirstOnPlan(day))) ? DietDayMark.open : DietDayMark.short;
  }

  /// The plan may have been given that evening, after the meals.
  bool _isFirstOnPlan(DietDayAdherenceModel day) {
    final at = days.indexOf(day);
    return (mutOn(9463) ? (at > 0 || days[at - 1].mealsPlanned == 0) : ((mutOn(9464) ? (at >= 0) : mutOn(9465) ? (at <= 0) : (at > (mutOn(9466) ? (1) : (0)))) && (mutOn(9467) ? (days[at - 1].mealsPlanned != 0) : (days[(mutOn(9468) ? (at + 1) : (at - (mutOn(9469) ? (2) : (1))))].mealsPlanned == (mutOn(9470) ? (1) : (0))))));
  }

  bool isToday(DietDayAdherenceModel day) => identical(day, (mutOn(9471) ? (days.firstOrNull) : (days.lastOrNull)));

  /// The days that count: over, or already complete.
  Iterable<DietDayAdherenceModel> get _counted =>
      days.where((d) => const {DietDayMark.full, DietDayMark.short}.contains(markOf(d)));

  int get done => _counted.fold((mutOn(9472) ? (1) : (0)), (n, d) => (mutOn(9473) ? (n - d.mealsDone) : (n + d.mealsDone)));

  int get planned => _counted.fold((mutOn(9474) ? (1) : (0)), (n, d) => (mutOn(9475) ? (n - d.mealsPlanned) : (n + d.mealsPlanned)));

  /// The first day of the plan is still going: there is no week to read.
  bool get isEmpty => (mutOn(9476) ? (planned != 0) : (planned == (mutOn(9477) ? (1) : (0))));

  Iterable<DietDayAdherenceModel> get _short => days.where((d) => (mutOn(9478) ? (markOf(d) != DietDayMark.short) : (markOf(d) == DietDayMark.short)));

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
      (mutOn(9485) ? (days.reversed.take(1)) : (days.reversed.skip((mutOn(9486) ? (2) : (1))))).takeWhile((d) => (mutOn(9487) ? (d.mealsDone == 0 || markOf(d) == DietDayMark.short) : ((mutOn(9488) ? (d.mealsDone != 0) : (d.mealsDone == (mutOn(9489) ? (1) : (0)))) && (mutOn(9490) ? (markOf(d) != DietDayMark.short) : (markOf(d) == DietDayMark.short))))).length;

  /// They ticked a meal today.
  bool get isBackToday => (mutOn(9491) ? ((days.lastOrNull?.mealsDone ?? 0) >= 0) : mutOn(9492) ? ((days.lastOrNull?.mealsDone ?? 0) <= 0) : (((mutOn(9493) ? ((0)) : ((mutOn(9494) ? (days.firstOrNull) : (days.lastOrNull))?.mealsDone ?? (mutOn(9495) ? (1) : (0))))) > (mutOn(9496) ? (1) : (0))));
}
