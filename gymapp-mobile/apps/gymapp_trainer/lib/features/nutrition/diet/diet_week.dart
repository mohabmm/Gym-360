import 'package:gymapp_core/gymapp_core.dart';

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
    if (day.mealsPlanned == 0) return DietDayMark.noPlan;
    if (day.mealsDone >= day.mealsPlanned) return DietDayMark.full;
    return isToday(day) || _isFirstOnPlan(day) ? DietDayMark.open : DietDayMark.short;
  }

  /// The plan may have been given that evening, after the meals.
  bool _isFirstOnPlan(DietDayAdherenceModel day) {
    final at = days.indexOf(day);
    return at > 0 && days[at - 1].mealsPlanned == 0;
  }

  bool isToday(DietDayAdherenceModel day) => identical(day, days.lastOrNull);

  /// The days that count: over, or already complete.
  Iterable<DietDayAdherenceModel> get _counted =>
      days.where((d) => const {DietDayMark.full, DietDayMark.short}.contains(markOf(d)));

  int get done => _counted.fold(0, (n, d) => n + d.mealsDone);

  int get planned => _counted.fold(0, (n, d) => n + d.mealsPlanned);

  /// The first day of the plan is still going: there is no week to read.
  bool get isEmpty => planned == 0;

  Iterable<DietDayAdherenceModel> get _short => days.where((d) => markOf(d) == DietDayMark.short);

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
      days.reversed.skip(1).takeWhile((d) => d.mealsDone == 0 && markOf(d) == DietDayMark.short).length;

  /// They ticked a meal today.
  bool get isBackToday => (days.lastOrNull?.mealsDone ?? 0) > 0;
}
